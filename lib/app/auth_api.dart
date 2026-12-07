import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:tange_ads/tange_ads.dart';

import '../app_configuration.dart';
import 'app_info.dart';

class HostAuthException implements Exception {
  const HostAuthException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// An authoritative authentication rejection, not a transport/permission error.
class HostSessionExpired extends HostAuthException {
  const HostSessionExpired() : super('登录已失效，请重新登录');
}

class HostSessionValidationTimeout extends HostAuthException {
  const HostSessionValidationTimeout() : super('登录校验超时，请检查网络后重试');
}

bool isExpiredSessionResponse(int status, [Object? body]) =>
    status == 401 || (body is Map && body['code'] == 401);

/// Host account state. Passwords are deliberately absent from this model.
class HostSession {
  const HostSession({
    required this.userId,
    required this.token,
    required this.nickname,
    required this.configuration,
  });

  final String userId;
  final String token;
  final String nickname;
  final DemoAppConfiguration configuration;

  HostSession withConfiguration(DemoAppConfiguration value) => HostSession(
      userId: userId, token: token, nickname: nickname, configuration: value);

  Map<String, Object> toJson() => {
        'userId': userId,
        'token': token,
        'nickname': nickname,
        'environment': configuration.environment.name,
        'appId': configuration.appId,
        'packageName': configuration.packageName,
      };

  static HostSession? fromJson(Map<String, dynamic> json) {
    final id = json['userId'];
    final token = json['token'];
    final appId = json['appId'];
    final packageName = json['packageName'];
    final environment = json['environment'];
    if (id is! String ||
        (int.tryParse(id) ?? 0) <= 0 ||
        (int.tryParse(id) ?? 0) > 0x7fffffff ||
        token is! String ||
        token.trim().isEmpty ||
        token.contains(RegExp(r'[\r\n]')) ||
        appId is! String ||
        appId.isEmpty ||
        packageName is! String ||
        packageName.isEmpty ||
        !DemoApiEnvironment.values.any((e) => e.name == environment)) {
      return null;
    }
    return HostSession(
      userId: id,
      token: token,
      nickname: json['nickname'] is String ? json['nickname'] as String : '',
      configuration: DemoAppConfiguration(
        environment:
            DemoApiEnvironment.values.firstWhere((e) => e.name == environment),
        appId: appId,
        packageName: packageName,
      ),
    );
  }
}

/// The iCam account API belongs to the Demo app, independently of the ad SDK.
class IcamAuthApi {
  IcamAuthApi({
    http.Client? client,
    TargetPlatform? platform,
    this.requestTimeout = const Duration(seconds: 15),
  })  : _client = client,
        _platform = platform;

  final http.Client? _client;
  final TargetPlatform? _platform;
  final Duration requestTimeout;

  static Uri host(DemoApiEnvironment environment) => Uri.parse(
        environment == DemoApiEnvironment.production
            ? 'https://api.plt.tange365.com'
            : 'https://api-test.tange365.com',
      );

  Future<HostSession> login({
    required DemoAppConfiguration configuration,
    required String username,
    required String password,
    required String areaCode,
    required bool consentAccepted,
  }) async {
    if (!consentAccepted) {
      throw const HostAuthException('请先阅读并同意用户协议和隐私政策');
    }
    if (username.trim().isEmpty || password.isEmpty) {
      throw const HostAuthException('请输入手机号或邮箱及密码');
    }
    if (!RegExp(r'^\d{1,4}$').hasMatch(areaCode)) {
      throw const HostAuthException('请输入有效的国家或地区区号');
    }
    final data = await _post(configuration, '/app/user/login', {
      'username': username.trim(),
      'pwd': password,
      'area_code': areaCode,
    });
    if (data is! Map<String, dynamic>) {
      throw const HostAuthException('登录响应缺少用户信息，请重试');
    }
    final session = HostSession.fromJson({
      'userId': data['id']?.toString(),
      'token': data['token'],
      'nickname': data['nickname'],
      'environment': configuration.environment.name,
      'appId': configuration.appId,
      'packageName': configuration.packageName,
    });
    if (session == null) {
      throw const HostAuthException('登录响应缺少有效用户 ID 或 token，请重试');
    }
    return session.withConfiguration(configuration);
  }

  /// Validate a restored identity before the host admits business navigation.
  Future<HostSession> authenticate(HostSession session) async {
    final client = _client ?? http.Client();
    try {
      final appInfo = await DemoAppInfo.load();
      final platform =
          (_platform ?? defaultTargetPlatform) == TargetPlatform.iOS
              ? 'ios'
              : 'android';
      final request = http.Request(
          'GET',
          Uri.parse(session.configuration.openApiHost)
              .replace(scheme: 'https')
              .resolve('/v2/auth/token'))
        ..followRedirects = false
        ..headers.addAll({
          ...TangeSdkVersion.httpHeaders,
          ...appInfo.headers,
          'Accept': 'application/json',
          'Authorization': session.token,
          'X-Tg-App-Id': session.configuration.appId,
          'X-Tg-App-Pkgname': session.configuration.packageName,
          'X-Tg-App-Platform': platform,
          'X-Tg-Platform': platform,
          'Accept-Language': 'zh-cn',
        });
      final response =
          await TangeHttp.send(client, request, timeout: requestTimeout);
      if (isExpiredSessionResponse(response.statusCode)) {
        throw const HostSessionExpired();
      }
      if (response.statusCode != 200) {
        throw HostAuthException('登录校验暂不可用（HTTP ${response.statusCode}），请重试');
      }
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (isExpiredSessionResponse(response.statusCode, body)) {
        throw const HostSessionExpired();
      }
      if (body is! Map ||
          body['ok'] != 1 ||
          body['code'] != 200 ||
          body['data'] is! Map ||
          body['data']['user_id'] is! int ||
          body['data']['user_id'].toString() != session.userId) {
        throw const HostAuthException('登录校验响应异常，请重试');
      }
      return session;
    } on HostAuthException {
      rethrow;
    } on TimeoutException {
      throw const HostSessionValidationTimeout();
    } on Object {
      throw const HostAuthException('无法完成登录校验，请检查网络后重试');
    } finally {
      if (_client == null) client.close();
    }
  }

  Future<Uri> agreementUrl(DemoAppConfiguration configuration,
      {required bool privacy}) async {
    final data = await _post(configuration,
        privacy ? '/app/privacy/detail/url' : '/app/protocol/detail/url', {});
    final uri = data is String ? Uri.tryParse(data) : null;
    if (uri == null ||
        !uri.hasAuthority ||
        !{'http', 'https'}.contains(uri.scheme) ||
        uri.userInfo.isNotEmpty) {
      throw const HostAuthException('协议地址不可用，请稍后重试');
    }
    return uri.replace(scheme: 'https');
  }

  Future<void> bindPush(HostSession session, String channel, String id,
      {bool? isTest}) async {
    await _post(
        session.configuration,
        '/app/user/push/update',
        {
          'token': session.token,
          'push_channel': channel,
          'push_id': id,
          if (isTest != null) 'is_test': isTest,
        },
        logBody: false);
  }

  Future<Object?> _post(DemoAppConfiguration configuration, String path,
      Map<String, Object> fields,
      {bool logBody = true}) async {
    final client = _client ?? http.Client();
    try {
      return await (() async {
        final appInfo = await DemoAppInfo.load();
        final request =
            http.Request('POST', host(configuration.environment).resolve(path))
              ..followRedirects = false
              ..headers.addAll(TangeSdkVersion.httpHeaders)
              ..headers.addAll(appInfo.headers)
              ..headers['Content-Type'] = 'application/json; charset=utf-8'
              ..headers['Accept'] = 'application/json'
              ..body = jsonEncode({
                ...fields,
                'appid': configuration.appId,
                'pkgname': configuration.packageName,
                'platform':
                    (_platform ?? defaultTargetPlatform) == TargetPlatform.iOS
                        ? 'ios'
                        : 'android',
                'version': appInfo.version,
                'version_no': appInfo.buildNumber,
                'app_version_no': appInfo.buildNumber,
                'appstore': 'default',
                'country_code': 'CN',
                'language': 'zh-cn',
              });
        // Push registration identifiers must stay out of diagnostics, including
        // when this host consumes an older published HTTP redactor.
        final response = logBody
            ? await TangeHttp.send(client, request, timeout: requestTimeout)
            : await client
                .send(request)
                .then(http.Response.fromStream)
                .timeout(requestTimeout);
        if (response.statusCode != 200) {
          throw HostAuthException('服务暂不可用（HTTP ${response.statusCode}），请稍后重试');
        }
        final envelope = jsonDecode(utf8.decode(response.bodyBytes));
        if (envelope is! Map<String, dynamic>) {
          throw const HostAuthException('服务器响应格式异常，请稍后重试');
        }
        if (envelope['ok'] != 1) {
          final message = envelope['msg'];
          throw HostAuthException(message is String && message.trim().isNotEmpty
              ? message.substring(0, message.length.clamp(0, 200))
              : '请求失败，请检查账号信息后重试');
        }
        return envelope['data'];
      })();
    } on HostAuthException {
      rethrow;
    } on TimeoutException {
      throw const HostAuthException('网络请求超时，请重试');
    } on FormatException {
      throw const HostAuthException('服务器响应格式异常，请稍后重试');
    } on Object {
      // Never surface raw transport errors that may contain request credentials.
      throw const HostAuthException('无法连接登录服务，请检查网络后重试');
    } finally {
      if (_client == null) client.close();
    }
  }
}

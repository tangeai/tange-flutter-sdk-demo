import 'package:tange_ads_example/platform/demo_host_channels.dart';
import 'support/app_info.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tange_ads/tange_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tange_ads_example/app/auth_api.dart';
import 'package:tange_ads_example/app/session_store.dart';
import 'package:tange_ads_example/app/login_credentials.dart';
import 'package:tange_ads_example/app_configuration.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(mockInstalledAppInfo);
  final configuration = DemoAppConfiguration.preset(DemoApiEnvironment.test);
  Future<HostSession> login(IcamAuthApi api, {bool consent = true}) =>
      api.login(
          configuration: configuration,
          username: ' demo@example.com ',
          password: 'test-only-password',
          areaCode: '86',
          consentAccepted: consent);
  http.Response success() => http.Response(
      jsonEncode({
        'ok': 1,
        'code': 200,
        'data': {'id': 42, 'token': 'test-only-token', 'nickname': 'Demo'},
      }),
      200);

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    test('authenticated push update uses business API on ${platform.name}',
        () async {
      final ios = platform == TargetPlatform.iOS;
      final api = IcamAuthApi(
          platform: platform,
          client: MockClient((request) async {
            expect(
                request.url,
                Uri.parse(
                    'https://api-test.tange365.com/app/user/push/update'));
            expect(request.method, 'POST');
            expect(request.followRedirects, isFalse);
            final body = jsonDecode(request.body) as Map;
            expect(body['token'], 'mock-session');
            expect(body['push_channel'], ios ? 'apple' : 'aliyun');
            expect(body['push_id'], 'mock-registration');
            expect(body['pkgname'], configuration.packageName);
            expect(body.containsKey('is_test'), ios);
            if (ios) expect(body['is_test'], isTrue);
            return http.Response('{"ok":1,"code":200}', 200);
          }));
      await api.bindPush(
          HostSession(
              userId: '1',
              token: 'mock-session',
              nickname: '',
              configuration: configuration),
          ios ? 'apple' : 'aliyun',
          'mock-registration',
          isTest: ios ? true : null);
    });
    test('host login sends the reference contract on ${platform.name}',
        () async {
      final api = IcamAuthApi(
          platform: platform,
          client: MockClient((request) async {
            expect(request.url.toString(),
                'https://api-test.tange365.com/app/user/login');
            expect(request.method, 'POST');
            expect(request.followRedirects, isFalse);
            expect(request.headers['X-Tg-Sdk-Version'],
                TangeSdkVersion.httpVersion);
            expect(request.headers['X-Tg-App-Sdk-Version'],
                TangeSdkVersion.httpVersion);
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['username'], 'demo@example.com');
            expect(body['pwd'], 'test-only-password');
            expect(body['area_code'], '86');
            expect(request.headers['X-Tg-App-Version'], '7.8.9');
            expect(body['version'], '7.8.9');
            expect(body['version_no'], '4321');
            expect(body['app_version_no'], '4321');
            expect(body['appid'], '1553153');
            expect(body['pkgname'], 'com.tange365.icam365');
            expect(body['platform'],
                platform == TargetPlatform.iOS ? 'ios' : 'android');
            expect(body.containsKey('token'), isFalse);
            return success();
          }));
      final session = await login(api);
      expect(session.userId, '42');
      expect(session.token, 'test-only-token');
      expect(session.toJson().containsKey('pwd'), isFalse);
      expect(session.toJson().containsKey('password'), isFalse);
    });
  }

  test('no request before consent', () async {
    var requests = 0;
    final api = IcamAuthApi(client: MockClient((_) async {
      requests++;
      return success();
    }));
    await expectLater(
        login(api, consent: false), throwsA(isA<HostAuthException>()));
    expect(requests, 0);
  });

  test('server errors and incomplete sessions do not become successful login',
      () async {
    for (final body in [
      {'ok': 0, 'code': 401, 'msg': '账号或密码错误'},
      {
        'ok': 1,
        'data': {'id': 42}
      },
      {
        'ok': 1,
        'data': {'id': 0, 'token': 'invalid'}
      },
      {
        'ok': 1,
        'data': {'id': 42, 'token': ' '}
      },
    ]) {
      final api = IcamAuthApi(
          client:
              MockClient((_) async => http.Response(jsonEncode(body), 200)));
      await expectLater(login(api), throwsA(isA<HostAuthException>()));
    }
  });

  test('bad JSON, HTTP redirects and timeout report safe errors', () async {
    for (final response in [
      http.Response('<html>error</html>', 200),
      http.Response('', 302)
    ]) {
      await expectLater(
          login(IcamAuthApi(client: MockClient((_) async => response))),
          throwsA(isA<HostAuthException>()));
    }
    final api = IcamAuthApi(
        requestTimeout: const Duration(milliseconds: 5),
        client: MockClient((_) => Completer<http.Response>().future));
    await expectLater(
        login(api),
        throwsA(isA<HostAuthException>()
            .having((e) => e.message, 'message', contains('超时'))));
  });

  test('policy URL comes from the host API and uses HTTPS', () async {
    final api = IcamAuthApi(client: MockClient((request) async {
      expect(request.url.path, '/app/privacy/detail/url');
      expect(jsonDecode(request.body)['language'], 'zh-cn');
      return http.Response(
          jsonEncode({
            'ok': 1,
            'data': 'http://api-test.tange365.com/app/privacy/detail'
          }),
          200);
    }));
    expect(
        (await api.agreementUrl(configuration, privacy: true)).scheme, 'https');
  });

  test('policy endpoint cannot open arbitrary device schemes', () async {
    final api = IcamAuthApi(
        client: MockClient((_) async => http.Response(
            jsonEncode({'ok': 1, 'data': 'file:///private/data'}), 200)));
    await expectLater(api.agreementUrl(configuration, privacy: false),
        throwsA(isA<HostAuthException>()));
  });

  test('session storage uses native vault, consent uses its own preference',
      () async {
    SharedPreferences.setMockInitialValues({});
    String? stored;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      DemoHostChannels.session,
      (MethodCall call) async {
        if (call.method == 'write') stored = call.arguments as String;
        if (call.method == 'delete') stored = null;
        return call.method == 'read' ? stored : null;
      },
    );
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DemoHostChannels.session, null));
    final store = HostSessionStore();
    expect(await store.hasConsent(), isFalse);
    await store.acceptConsent();
    final session = HostSession(
        userId: '42',
        token: 'test-only-token',
        nickname: 'Demo',
        configuration: configuration);
    const credentials = HostLoginCredentials(
        username: 'demo@example.com',
        password: ' whitespace-preserved ',
        areaCode: '86');
    await store.save(session, credentials: credentials);
    expect((await store.read())?.session.token, session.token);
    expect(
        (await store.read())?.credentials?.password, ' whitespace-preserved ');
    expect((await store.read())?.session.configuration, configuration);
    final validRecord = stored!;
    final envelope = jsonDecode(validRecord) as Map<String, dynamic>;
    expect(envelope['version'], 2);
    expect(envelope['credentials']['username'], 'demo@example.com');
    for (final credentials in [
      null,
      {'username': 'demo', 'password': '', 'areaCode': '86'},
      {'username': 'demo', 'password': 'test', 'areaCode': 'invalid'}
    ]) {
      stored = jsonEncode({...envelope, 'credentials': credentials});
      expect((await store.read())?.session.token, session.token);
      expect((await store.read())?.credentials, isNull);
    }
    for (final invalid in [
      session.toJson(),
      {...envelope, 'version': 3},
      {
        ...envelope,
        'session': {...session.toJson(), 'token': ''}
      }
    ]) {
      stored = jsonEncode(invalid);
      expect(await store.read(), isNull);
      expect(stored, isNull);
    }
    stored = validRecord;
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {HostSessionStore.consentKey});
    stored = '{broken-json';
    expect(await store.read(), isNull);
    expect(stored, isNull);
    expect(await store.hasConsent(), isTrue);
  });
  final saved = HostSession(
      userId: '42',
      token: 'cached-token',
      nickname: '',
      configuration: configuration.withOpenApiHost('http://discovered.test'));
  test(
      'restore auth uses HTTPS trusted EP host, app version and numeric SDK headers',
      () async {
    final api = IcamAuthApi(
        platform: TargetPlatform.iOS,
        client: MockClient((r) async {
          expect(r.url.toString(), 'https://discovered.test/v2/auth/token');
          expect(r.method, 'GET');
          expect(r.followRedirects, isFalse);
          expect(r.headers['Authorization'], saved.token);
          expect(r.headers['X-Tg-App-Version'], '7.8.9');
          expect(r.headers['X-Tg-Sdk-Version'], TangeSdkVersion.httpVersion);
          expect(
              r.headers['X-Tg-App-Sdk-Version'], TangeSdkVersion.httpVersion);
          expect(r.headers['X-Tg-App-Id'], configuration.appId);
          expect(r.headers['X-Tg-App-Pkgname'], configuration.packageName);
          expect(r.body, isEmpty);
          return http.Response(
              '{"ok":1,"code":200,"data":{"user_id":42}}', 200);
        }));
    expect(await api.authenticate(saved), same(saved));
  });
  test('only explicit auth rejection expires a restored session', () async {
    for (final response in [
      http.Response('', 401),
      http.Response('{"ok":0,"code":401}', 200)
    ]) {
      await expectLater(
          IcamAuthApi(client: MockClient((_) async => response))
              .authenticate(saved),
          throwsA(isA<HostSessionExpired>()));
    }
    for (final response in [
      http.Response('', 403),
      http.Response('', 500),
      http.Response('bad json', 200),
      http.Response('{"ok":1,"code":200,"data":{"user_id":13}}', 200)
    ]) {
      await expectLater(
          IcamAuthApi(client: MockClient((_) async => response))
              .authenticate(saved),
          throwsA(allOf(
              isA<HostAuthException>(), isNot(isA<HostSessionExpired>()))));
    }
  });
  test('auth deadline is bounded and transport errors cannot expose a token',
      () async {
    final pending = Completer<http.Response>();
    final api = IcamAuthApi(
        requestTimeout: const Duration(milliseconds: 10),
        client: MockClient((_) => pending.future));
    await expectLater(
        api.authenticate(saved), throwsA(isA<HostSessionValidationTimeout>()));
    pending.complete(http.Response('', 200));
    try {
      await IcamAuthApi(
              client: MockClient((_) async => throw Exception(saved.token)))
          .authenticate(saved);
      fail('Expected failure');
    } on HostAuthException catch (e) {
      expect(e, isNot(isA<HostSessionExpired>()));
      expect(e.message, isNot(contains(saved.token)));
    }
  });
}

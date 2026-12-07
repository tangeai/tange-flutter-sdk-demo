import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:tange_ads/tange_ads.dart';

import 'auth_api.dart';
import 'app_info.dart';

class DeviceListException implements Exception {
  const DeviceListException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Only display fields are retained. Camera credentials never enter the UI model.
class DemoDevice {
  const DemoDevice(
      {required this.id,
      required this.name,
      this.product = '',
      this.isOwner,
      this.online,
      this.thumbnail,
      this.thumbnailAt,
      this.offlineAt,
      this.batteryPercent,
      this.charging = false,
      this.batteryLow = false});
  final String id, name, product;
  final bool? online, isOwner;
  final String? thumbnail;
  final DateTime? thumbnailAt, offlineAt;
  final int? batteryPercent;
  final bool charging, batteryLow;
}

class DevicePage {
  const DevicePage(this.devices, this.total, this.nextOffset,
      {this.detailsUpdating = false, this.detailsIncomplete = false});
  final List<DemoDevice> devices;
  final int total, nextOffset;
  final bool detailsUpdating, detailsIncomplete;
  bool get hasMore => nextOffset < total;
}

/// App-owned display queries matching Android Core's DeviceInfoQuery.
/// No RAPID/camera library or business API dependency is added to the ad SDK.
class DemoDeviceApi {
  DemoDeviceApi(
      {http.Client? client,
      TargetPlatform? platform,
      this.requestTimeout = const Duration(seconds: 15)})
      : _client = client,
        _platform = platform;
  final http.Client? _client;
  final TargetPlatform? _platform;
  final Duration requestTimeout;

  Future<DevicePage> fetch(HostSession session,
      {int offset = 0,
      int limit = 20,
      void Function(DevicePage)? onUpdate}) async {
    final data = await _post(session, '/v2/device/list', {
      'uuid': '',
      'device_id': '',
      'name': '',
      'offset': offset,
      'limit': limit,
    });
    if (data is! Map<String, dynamic> ||
        data['items'] is! List ||
        data['total'] is! int) {
      throw const DeviceListException('设备列表格式异常，请重试');
    }
    final items = data['items'] as List;
    final devices = items.map((item) {
      if (item is! Map<String, dynamic> ||
          item['device_id'] is! String ||
          (item['device_id'] as String).isEmpty) {
        throw const DeviceListException('设备信息格式异常，请重试');
      }
      return DemoDevice(
          id: item['device_id'] as String,
          name: item['device_name'] is String
              ? item['device_name'] as String
              : '',
          product: item['product_name'] is String
              ? item['product_name'] as String
              : '',
          isOwner: item['is_owner'] is bool ? item['is_owner'] as bool : null);
    }).toList();
    final total = data['total'] as int;
    if (total < 0 || (devices.isEmpty && offset < total)) {
      throw const DeviceListException('设备分页数据异常，请重试');
    }
    if (devices.isEmpty) return DevicePage(devices, total, offset);
    final ids = devices.map((d) => d.id).join(',');
    final extras = List.generate(3, (_) => <String, dynamic>{});
    var completed = 0;
    var incomplete = false;
    var expired = false;
    DevicePage snapshot() => DevicePage(
        devices.map((d) {
          final status = extras[0][d.id];
          final cover = extras[1][d.id];
          final battery = extras[2][d.id];
          final online = status is Map ? status['is_online'] : null;
          final url = cover is Map ? cover['image_path'] : null;
          final uri = url is String ? Uri.tryParse(url) : null;
          final percent = battery is Map ? battery['qoe'] : null;
          return DemoDevice(
              id: d.id,
              name: d.name,
              product: d.product,
              isOwner: d.isOwner,
              online: online is bool ? online : null,
              offlineAt: status is Map ? _timestamp(status['down_at']) : null,
              thumbnail: uri != null &&
                      uri.host.isNotEmpty &&
                      {'https', 'http'}.contains(uri.scheme) &&
                      uri.userInfo.isEmpty
                  ? url as String
                  : null,
              thumbnailAt:
                  cover is Map ? _timestamp(cover['event_time']) : null,
              // Core uses -1 for devices without a battery. Unknown is not 0%.
              batteryPercent: percent is int && percent >= 0 && percent <= 100
                  ? percent
                  : null,
              charging: battery is Map && battery['is_charging'] == true,
              batteryLow: battery is Map && battery['is_qoe_low'] == true);
        }).toList(),
        total,
        offset + items.length,
        detailsUpdating: completed < extras.length,
        detailsIncomplete: incomplete);

    onUpdate?.call(snapshot());
    // Batch each endpoint by page. Slow/failed optional queries never hide the
    // primary list or delay another query's display update.
    Future<void> optional(int index, String path) async {
      try {
        final value = await _post(session, path, {'device_id': ids});
        if (value is Map<String, dynamic>) {
          extras[index] = value;
        } else {
          incomplete = true;
        }
      } on HostSessionExpired {
        expired = true;
        rethrow;
      } on DeviceListException {
        incomplete = true;
      }
      completed++;
      if (!expired) onUpdate?.call(snapshot());
    }

    await Future.wait([
      optional(0, '/v2/device/online'),
      optional(1, '/v2/device/thumbnail'),
      optional(2, '/v2/stats/battery'),
    ], eagerError: true);
    return snapshot();
  }

  static DateTime? _timestamp(Object? value) {
    if (value is! int || value <= 0) return null;
    // Core's up_at/down_at/event_time are epoch seconds; tolerate milliseconds.
    final milliseconds = value < 100000000000 ? value * 1000 : value;
    if (milliseconds > 8640000000000000) return null;
    return DateTime.fromMillisecondsSinceEpoch(milliseconds);
  }

  Future<Object?> _post(
      HostSession session, String path, Map<String, Object> body) async {
    final client = _client ?? http.Client();
    try {
      return await (() async {
        final appInfo = await DemoAppInfo.load();
        final platform =
            (_platform ?? defaultTargetPlatform) == TargetPlatform.iOS
                ? 'ios'
                : 'android';
        final request = http.Request(
            'POST', Uri.parse(session.configuration.openApiHost).resolve(path))
          ..followRedirects = false
          ..headers.addAll({
            ...TangeSdkVersion.httpHeaders,
            ...appInfo.headers,
            'Content-Type': 'application/json; charset=utf-8',
            'Accept': 'application/json',
            'Authorization': session.token,
            'X-Tg-App-Id': session.configuration.appId,
            'X-Tg-App-Pkgname': session.configuration.packageName,
            'X-Tg-App-Platform': platform,
            'X-Tg-Platform': platform,
            'Accept-Language': 'zh-cn',
          })
          ..body = jsonEncode(body);
        final response =
            await TangeHttp.send(client, request, timeout: requestTimeout);
        if (isExpiredSessionResponse(response.statusCode)) {
          throw const HostSessionExpired();
        }
        if (response.statusCode != 200) {
          throw DeviceListException(
              '设备服务暂不可用（HTTP ${response.statusCode}），请稍后重试');
        }
        final envelope = jsonDecode(utf8.decode(response.bodyBytes));
        if (isExpiredSessionResponse(response.statusCode, envelope)) {
          throw const HostSessionExpired();
        }
        if (envelope is! Map<String, dynamic>) throw const FormatException();
        if (envelope['ok'] != 1 || envelope['code'] != 200) {
          throw const DeviceListException('获取设备失败，请稍后重试或重新登录');
        }
        return envelope['data'];
      })();
    } on HostSessionExpired {
      rethrow;
    } on DeviceListException {
      rethrow;
    } on TimeoutException {
      throw const DeviceListException('设备请求超时，请下拉重试');
    } on Object {
      throw const DeviceListException('无法获取设备，请检查网络后重试');
    } finally {
      if (_client == null) client.close();
    }
  }
}

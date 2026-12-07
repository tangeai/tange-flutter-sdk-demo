import 'support/app_info.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tange_ads/tange_ads.dart';
import 'package:tange_ads_example/app/auth_api.dart';
import 'package:tange_ads_example/app/device_api.dart';
import 'package:tange_ads_example/app_configuration.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(mockInstalledAppInfo);
  final session = HostSession(
      userId: '42',
      token: 'test-token',
      nickname: '',
      configuration: DemoAppConfiguration.preset(DemoApiEnvironment.test));
  http.Response ok(Object data) =>
      http.Response(jsonEncode({'ok': 1, 'code': 200, 'data': data}), 200);
  test(
      'device requests use current EP result without changing persisted identity',
      () async {
    final resolved =
        session.configuration.withOpenApiHost('https://ep-selected.test');
    final current = session.withConfiguration(resolved);
    expect(resolved, session.configuration);
    expect(current.toJson(), session.toJson());
    final api = DemoDeviceApi(client: MockClient((request) async {
      expect(request.url.host, 'ep-selected.test');
      expect(request.headers['Authorization'], 'test-token');
      return ok({'items': [], 'total': 0});
    }));
    expect((await api.fetch(current)).devices, isEmpty);
  });
  test(
      'RAPID v2 protocol, pagination, authenticated headers and optional enrichment',
      () async {
    final requests = <http.Request>[];
    final api = DemoDeviceApi(
        platform: TargetPlatform.iOS,
        client: MockClient((r) async {
          requests.add(r);
          if (r.url.path.endsWith('/list')) {
            expect(jsonDecode(r.body), {
              'uuid': '',
              'device_id': '',
              'name': '',
              'offset': 20,
              'limit': 20
            });
            return ok({
              'items': [
                {
                  'device_id': 'camera1',
                  'device_name': 'Front door',
                  'product_name': 'Camera',
                  'is_owner': false,
                  'password': 'discard-me'
                }
              ],
              'total': 21
            });
          }
          expect(jsonDecode(r.body), {'device_id': 'camera1'});
          if (r.url.path.endsWith('/online')) {
            return ok({
              'camera1': {'is_online': true, 'down_at': 1793900000}
            });
          }
          if (r.url.path.endsWith('/battery')) {
            return ok({
              'camera1': {'qoe': 72, 'is_charging': true, 'is_qoe_low': false}
            });
          }
          return ok({
            'camera1': {
              'image_path': 'https://example.test/image.jpg',
              'event_time': 1793950000
            }
          });
        }));
    final page = await api.fetch(session, offset: 20);
    expect(page.devices.single.name, 'Front door');
    expect(page.devices.single.online, true);
    expect(page.devices.single.thumbnail, 'https://example.test/image.jpg');
    expect(
        page.devices.single.thumbnailAt?.millisecondsSinceEpoch, 1793950000000);
    expect(
        page.devices.single.offlineAt?.millisecondsSinceEpoch, 1793900000000);
    expect(page.devices.single.isOwner, false);
    expect(page.devices.single.batteryPercent, 72);
    expect(page.devices.single.charging, true);
    expect(page.detailsUpdating, false);
    expect(page.detailsIncomplete, false);
    expect(requests, hasLength(4));
    expect(page.nextOffset, 21);
    expect(page.hasMore, false);
    for (final r in requests) {
      expect(r.url.host, 'openapi-test.tange365.com');
      expect(r.headers['Authorization'], 'test-token');
      expect(r.headers['X-Tg-App-Id'], session.configuration.appId);
      expect(r.headers['X-Tg-App-Platform'], 'ios');
      expect(r.headers['X-Tg-App-Version'], '7.8.9');
      expect(r.headers['X-Tg-Sdk-Version'], TangeSdkVersion.code.toString());
      expect(r.headers['X-Tg-App-Sdk-Version'], TangeSdkVersion.httpVersion);
      expect(r.headers['X-Tg-Sdk-Version'], matches(RegExp(r'^[1-9][0-9]*$')));
      expect(r.followRedirects, false);
    }
  });
  test('empty list skips enrichment', () async {
    var count = 0;
    final api = DemoDeviceApi(client: MockClient((_) async {
      count++;
      return ok({'items': [], 'total': 0});
    }));
    expect((await api.fetch(session)).devices, isEmpty);
    expect(count, 1);
  });
  test('optional status and thumbnail failure preserves primary devices',
      () async {
    final api = DemoDeviceApi(
        client: MockClient((r) async => r.url.path.endsWith('/list')
            ? ok({
                'items': [
                  {'device_id': 'a', 'device_name': 'A'}
                ],
                'total': 1
              })
            : http.Response('', 500)));
    final page = await api.fetch(session);
    final device = page.devices.single;
    expect(device.name, 'A');
    expect(device.online, isNull);
    expect(device.thumbnail, isNull);
    expect(device.batteryPercent, isNull);
    expect(page.detailsIncomplete, true);
  });
  test(
      'primary list and completed details publish before a slow optional query',
      () async {
    final pending = <String, Completer<http.Response>>{};
    final pages = <DevicePage>[];
    final api = DemoDeviceApi(client: MockClient((request) async {
      if (request.url.path.endsWith('/list')) {
        return ok({
          'items': [
            {'device_id': 'a', 'device_name': 'Door'}
          ],
          'total': 1
        });
      }
      return (pending[request.url.path] = Completer<http.Response>()).future;
    }));
    final future = api.fetch(session, onUpdate: pages.add);
    for (var i = 0; i < 20 && pending.length < 3; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(pending, hasLength(3));
    expect(pages.single.devices.single.name, 'Door');
    expect(pages.single.detailsUpdating, true);
    pending['/v2/device/thumbnail']!.complete(ok({
      'a': {'image_path': 'https://example.test/cover.jpg'}
    }));
    pending['/v2/device/online']!.complete(ok({
      'a': {'is_online': false}
    }));
    for (var i = 0; i < 20 && pages.length < 3; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(
        pages.last.devices.single.thumbnail, 'https://example.test/cover.jpg');
    expect(pages.last.devices.single.online, false);
    expect(pages.last.detailsUpdating, true);
    pending['/v2/stats/battery']!
        .completeError(TimeoutException('optional timeout'));
    final finalPage = await future;
    expect(
        finalPage.devices.single.thumbnail, 'https://example.test/cover.jpg');
    expect(finalPage.detailsIncomplete, true);
    expect(finalPage.detailsUpdating, false);
  });
  test('unsupported battery and invalid optional fields remain unknown',
      () async {
    for (final percent in [-1, 101, '70', null]) {
      final api = DemoDeviceApi(client: MockClient((request) async {
        if (request.url.path.endsWith('/list')) {
          return ok({
            'items': [
              {'device_id': 'a'}
            ],
            'total': 1
          });
        }
        if (request.url.path.endsWith('/online')) {
          return ok({
            'a': {'is_online': 'false', 'down_at': -1}
          });
        }
        if (request.url.path.endsWith('/battery')) {
          return ok({
            'a': {'qoe': percent}
          });
        }
        return ok({
          'a': {
            'image_path': 'https://user:secret@example.test/x',
            'event_time': 99999999999999999
          }
        });
      }));
      final device = (await api.fetch(session)).devices.single;
      expect(device.batteryPercent, isNull);
      expect(device.thumbnail, isNull);
      expect(device.thumbnailAt, isNull);
      expect(device.offlineAt, isNull);
      expect(device.online, isNull);
      expect(device.isOwner, isNull);
    }
  });
  test('malformed and rejected pages cannot masquerade as empty devices',
      () async {
    for (final response in [
      ok({'list': [], 'total': 0}),
      ok({'items': [], 'total': 1}),
    ]) {
      final api = DemoDeviceApi(client: MockClient((_) async => response));
      await expectLater(
          api.fetch(session), throwsA(isA<DeviceListException>()));
    }
  });
  test('transport errors never expose request credentials', () async {
    final api = DemoDeviceApi(
        client: MockClient((_) async => throw Exception(session.token)));
    try {
      await api.fetch(session);
      fail('Expected exception');
    } on DeviceListException catch (e) {
      expect(e.message, isNot(contains(session.token)));
    }
  });
  test(
      'HTTP and business 401 escape optional downgrade; 403 is not session expiry',
      () async {
    for (final response in [
      http.Response('', 401),
      http.Response('{"ok":0,"code":401}', 200)
    ]) {
      await expectLater(
          DemoDeviceApi(client: MockClient((_) async => response))
              .fetch(session),
          throwsA(isA<HostSessionExpired>()));
    }
    await expectLater(
        DemoDeviceApi(client: MockClient((_) async => http.Response('', 403)))
            .fetch(session),
        throwsA(isA<DeviceListException>()));
    final hanging = Completer<http.Response>();
    final updates = <DevicePage>[];
    final api = DemoDeviceApi(client: MockClient((r) async {
      if (r.url.path == '/v2/device/list') {
        return ok({
          'items': [
            {'device_id': 'd'}
          ],
          'total': 1
        });
      }
      if (r.url.path == '/v2/device/online') return http.Response('', 401);
      return hanging.future;
    }));
    await expectLater(api.fetch(session, onUpdate: updates.add),
        throwsA(isA<HostSessionExpired>()));
    final count = updates.length;
    hanging.complete(ok({}));
    await Future<void>.delayed(Duration.zero);
    expect(updates.length, count);
  });
}

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads/tange_ads.dart';
import 'package:tange_ads_example/app/ad_initialization.dart';
import 'package:tange_ads_example/app_configuration.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];
  final config = DemoAppConfiguration.preset(DemoApiEnvironment.test);

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('com.tange.ads/logs'), (_) async => null);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('com.tange.ads/logs'), null);
  });

  test(
      'concurrent consumers share startup and login does not restart a ready SDK',
      () async {
    final completed = Completer<void>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, (call) async {
      calls.add(call);
      await completed.future;
      return null;
    });
    final ads = DemoAdInitialization();
    final first = ads.initialize(config);
    final second = ads.initialize(config);
    completed.complete();
    await Future.wait([first, second]);
    await ads.initialize(config, userId: 42, token: 'test-token');
    expect(calls, hasLength(1));
    expect(calls.single.arguments['userId'], 0);
  });

  test('failed startup can retry with identity but never reports ready early',
      () async {
    var fail = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, (call) async {
      calls.add(call);
      if (fail) throw PlatformException(code: 'initialization_failed');
      return null;
    });
    final ads = DemoAdInitialization();
    await expectLater(
        ads.initialize(config), throwsA(isA<PlatformException>()));
    fail = false;
    await ads.initialize(config, userId: 42, token: 'test-token');
    expect(calls, hasLength(2));
    expect(calls.last.arguments['token'], 'test-token');
  });

  test('changing app configuration cannot reuse the previously ready runtime',
      () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, (call) async {
      calls.add(call);
      return null;
    });
    final ads = DemoAdInitialization();
    await ads.initialize(config);
    await expectLater(
        ads.initialize(
            DemoAppConfiguration.preset(DemoApiEnvironment.production)),
        throwsA(isA<PlatformException>()
            .having((e) => e.code, 'code', 'ad_configuration_changed')));
    expect(calls, hasLength(1));
  });

  test('pending disabled guest does not consume a new login initialization',
      () async {
    final guestResult = Completer<void>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, (call) async {
      calls.add(call);
      if (call.method == 'initialize' && call.arguments['userId'] == 0) {
        await guestResult.future;
        throw PlatformException(
            code: 'initialization_not_started', message: 'ads_disabled');
      }
      return null;
    });
    final ads = DemoAdInitialization();
    final guest =
        expectLater(ads.initialize(config), throwsA(isA<PlatformException>()));
    final login = ads.initialize(config, userId: 42, token: 'test-token');
    await Future<void>.delayed(Duration.zero);
    expect(calls, hasLength(1));
    guestResult.complete();
    await Future.wait([guest, login]);
    expect(calls, hasLength(2));
    expect(calls.last.arguments['token'], 'test-token');
    await ads.initialize(config, userId: 42, token: 'test-token');
    expect(calls, hasLength(2));
  });

  test('login identity is applied after pending guest initialization',
      () async {
    final ready = Completer<void>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, (call) async {
      calls.add(call);
      if (call.method == 'initialize') await ready.future;
      return null;
    });
    final ads = DemoAdInitialization();
    final initialize = ads.initialize(config);
    final login = ads.updateIdentity(userId: 42, token: 'test-token');
    await Future<void>.delayed(Duration.zero);
    expect(calls.map((call) => call.method), ['initialize']);
    ready.complete();
    await Future.wait([initialize, login]);
    expect(calls.map((call) => call.method), ['initialize', 'updateUserInfo']);
    expect(calls.last.arguments['userId'], 42);
  });

  test(
      'automatic consumers reuse failure; explicit retry starts another attempt',
      () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, (call) async {
      calls.add(call);
      throw PlatformException(code: 'initialization_failed');
    });
    final ads = DemoAdInitialization();
    await expectLater(
        ads.initialize(config), throwsA(isA<PlatformException>()));
    await expectLater(
        ads.initialize(config), throwsA(isA<PlatformException>()));
    expect(calls, hasLength(1));
    await expectLater(
        ads.initialize(config, retry: true), throwsA(isA<PlatformException>()));
    expect(calls, hasLength(2));
  });
}

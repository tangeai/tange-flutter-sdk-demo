import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads/tange_ads.dart';
import 'package:tange_ads_example/app/auth_api.dart';
import 'package:tange_ads_example/app/demo_routes.dart';
import 'package:tange_ads_example/app/device_api.dart';
import 'package:tange_ads_example/app/device_card.dart';
import 'package:tange_ads_example/app/device_information_page.dart';
import 'package:tange_ads_example/app/device_list_page.dart';
import 'package:tange_ads_example/app_configuration.dart';

class _DeviceApi extends DemoDeviceApi {
  @override
  Future<DevicePage> fetch(HostSession session,
          {int offset = 0,
          int limit = 20,
          void Function(DevicePage)? onUpdate}) async =>
      const DevicePage([
        DemoDevice(
            id: 'fixture-camera',
            name: 'Door camera',
            product: 'Outdoor',
            isOwner: false,
            online: false,
            batteryPercent: 42)
      ], 1, 1);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];
  final nav = GlobalKey<NavigatorState>();
  final page = GlobalKey<DeviceListPageState>();
  late StateSetter update;
  var ready = true;
  Future<Object?> Function(MethodCall)? response;
  final session = HostSession(
      userId: '42',
      token: 'fixture-token',
      nickname: '',
      configuration: DemoAppConfiguration.preset(DemoApiEnvironment.test));
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  List<MethodCall> getLoads() =>
      calls.where((c) => c.method == 'loadInterstitial').toList();
  setUp(() {
    calls.clear();
    ready = true;
    response = null;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    messenger.setMockMethodCallHandler(SystemChannels.platform_views,
        (call) async => call.method == 'create' ? 1 : null);
    messenger.setMockMethodCallHandler(TangeAds.channel, (call) async {
      if (call.method.contains('Interstitial')) {
        calls.add(call);
        if (response != null) return response!(call);
        if (call.method == 'loadInterstitial') {
          return {
            'reason': call.arguments['autoShow'] == true ? 'closed' : 'ready',
            'shown': call.arguments['autoShow'] == true
          };
        }
      }
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(TangeAds.channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    debugDefaultTargetPlatformOverride = null;
  });
  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
        navigatorKey: nav,
        navigatorObservers: [demoRouteObserver],
        home: StatefulBuilder(builder: (context, setter) {
          update = setter;
          return Scaffold(
              appBar: AppBar(title: const Text('设备列表')),
              body: DeviceListPage(
                  key: page,
                  session: session,
                  api: _DeviceApi(),
                  adsReady: ready,
                  onRetryAds: () async {}));
        })));
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byType(DeviceCard).first);
    await tester.pumpAndSettle();
    expect(find.byType(DeviceInformationPage), findsOneWidget);
  }

  Future<void> back(WidgetTester tester) async {
    nav.currentState!.pop();
    await tester.pumpAndSettle();
  }

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    sceneTest(
        '$platform only details return promotes the same preload after transition',
        (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      await show(tester);
      expect(getLoads(), isEmpty);
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      unawaited(nav.currentState!.push<void>(MaterialPageRoute(
          builder: (_) => const Scaffold(body: Text('Unrelated')))));
      await tester.pumpAndSettle();
      await back(tester);
      expect(getLoads(), isEmpty);
      final tap =
          tester.widget<DeviceCard>(find.byType(DeviceCard).first).onTap!;
      tap();
      tap();
      await tester.pumpAndSettle();
      expect(find.text('设备信息'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('设备型号'), 200,
          scrollable: find
              .descendant(
                  of: find.byKey(const Key('device-information')),
                  matching: find.byType(Scrollable))
              .first);
      expect(find.text('设备型号'), findsOneWidget);
      expect(getLoads(), hasLength(1));
      expect(getLoads().single.arguments['autoShow'], false);
      expect(getLoads().single.arguments['placementId'],
          platform == TargetPlatform.iOS ? 'YOUR_IOS_RETURN_INTERSTITIAL_ID' : 'YOUR_ANDROID_RETURN_INTERSTITIAL_ID');
      nav.currentState!.pop();
      await tester.pump();
      expect(getLoads(), hasLength(1),
          reason: 'No show during the reverse transition');
      await tester.pumpAndSettle();
      expect(find.text('设备列表'), findsOneWidget);
      expect(getLoads(), hasLength(2));
      expect(getLoads().last.arguments['autoShow'], true);
      expect(getLoads().last.arguments['sessionId'],
          getLoads().first.arguments['sessionId']);
      expect(calls.last.method, 'disposeInterstitial');
    });
  }
  sceneTest('pending preload is promoted; leaving list cancels late display',
      (tester) async {
    final preload = Completer<Object?>(), display = Completer<Object?>();
    response = (call) async => call.method == 'loadInterstitial'
        ? (call.arguments['autoShow'] == true ? display.future : preload.future)
        : null;
    await show(tester);
    await open(tester);
    await back(tester);
    expect(getLoads().map((c) => c.arguments['autoShow']), [false, true]);
    unawaited(nav.currentState!.push<void>(MaterialPageRoute(
        builder: (_) => const Scaffold(body: Text('Another page')))));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'disposeInterstitial');
    preload.complete({'reason': 'ready'});
    display.complete({'reason': 'disposed'});
    await tester.pumpAndSettle();
    await back(tester);
    expect(getLoads(), hasLength(2));
    expect(tester.takeException(), isNull);
  });
  sceneTest('session removal while detail is open never shows on forced return',
      (tester) async {
    await show(tester);
    await open(tester);
    nav.currentState!.popUntil((route) => route.isFirst);
    await tester.pumpWidget(const MaterialApp(home: Text('Login')));
    await tester.pumpAndSettle();
    expect(getLoads(), hasLength(1));
    expect(calls.last.method, 'disposeInterstitial');
    expect(tester.takeException(), isNull);
  });
  sceneTest(
      'detail works before ads ready, readiness begins preload, loss cancels',
      (tester) async {
    ready = false;
    await show(tester);
    await open(tester);
    expect(getLoads(), isEmpty);
    update(() => ready = true);
    await tester.pumpAndSettle();
    expect(getLoads(), hasLength(1));
    update(() => ready = false);
    await tester.pumpAndSettle();
    await back(tester);
    expect(getLoads(), hasLength(1));
    expect(calls.last.method, 'disposeInterstitial');
  });
  sceneTest('load failure never blocks return or the next device visit',
      (tester) async {
    response = (call) async => call.method == 'loadInterstitial'
        ? {'reason': 'load_failed', 'shown': false}
        : null;
    await show(tester);
    await open(tester);
    await back(tester);
    expect(find.text('设备列表'), findsOneWidget);
    await open(tester);
    await back(tester);
    expect(getLoads(), hasLength(4));
    expect(getLoads()[0].arguments['sessionId'],
        isNot(getLoads()[2].arguments['sessionId']));
  });
  sceneTest('native tool navigation invalidates pending return',
      (tester) async {
    await show(tester);
    await open(tester);
    await page.currentState!.cancelPendingInterstitial();
    await back(tester);
    expect(getLoads(), hasLength(1));
  });
}

void sceneTest(String name, Future<void> Function(WidgetTester) body) {
  testWidgets(name, (tester) async {
    try {
      await body(tester);
    } finally {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

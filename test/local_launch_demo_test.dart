import 'package:tange_ads_example/platform/demo_host_channels.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads/tange_ads.dart';
import 'package:tange_ads_example/ad_demo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  var enabled = false, failRead = false, localMixedPlacement = '';
  const labels = ['SDK 原生全屏开屏', 'SDK 默认 Flutter 启动页', '自定义布局（需支持嵌入式开屏）'];

  setUp(() {
    enabled = false;
    failRead = false;
    localMixedPlacement = '';
    calls.clear();
    messenger.setMockMethodCallHandler(DemoHostChannels.localAds, (call) async {
      if (failRead) throw PlatformException(code: 'unavailable');
      if (call.method == 'isEnabled') return enabled;
      if (call.method == 'mixedSplashPlacementId') {
        return localMixedPlacement;
      }
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform_views,
        (call) async => call.method == 'create' ? 1 : null);
    messenger.setMockMethodCallHandler(TangeAds.channel, (call) async {
      calls.add(call);
      if (call.method == 'capabilities') {
        return {
          'embeddedSplash': defaultTargetPlatform == TargetPlatform.android
        };
      }
      if (call.method == 'showDiagnostics') enabled = false;
      if (call.method == 'showLaunch' || call.method == 'startLaunch') {
        return {'reason': 'closed'};
      }
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(DemoHostChannels.localAds, null);
    messenger.setMockMethodCallHandler(TangeAds.channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
  });

  Future<void> mount(WidgetTester tester,
      {bool ready = true,
      bool embeddedSupported = true,
      String mixedSplashPlacementId = ''}) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
        home: DemoApp(
      initiallyReady: ready,
      initialEmbeddedSupported: embeddedSupported,
      initializeOnEntry: false,
      mixedSplashPlacementId: mixedSplashPlacementId,
    )));
    await tester.pumpAndSettle();
  }

  void expectEnabled(WidgetTester tester, bool value) {
    for (final label in [...labels, '激励视频演示']) {
      expect(
          tester
                  .widget<OutlinedButton>(
                      find.widgetWithText(OutlinedButton, label))
                  .onPressed !=
              null,
          value,
          reason: label);
    }
  }

  Future<void> resume(WidgetTester tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  testWidgets(
      'switch gates all entries, resume refreshes, each entry passes its ID',
      (tester) async {
    await mount(tester);
    expect(find.text('广告位曝光记录'), findsNothing,
        reason: 'the impression browser belongs to native diagnostics');
    expectEnabled(tester, false);
    expect(
        calls.where(
            (c) => c.method == 'showLaunch' || c.method == 'startLaunch'),
        isEmpty);
    enabled = true;
    await resume(tester);
    expectEnabled(tester, true);
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final expectedIds = ios
        ? List.filled(labels.length, 'YOUR_IOS_SPLASH_ID')
        : ['YOUR_ANDROID_NATIVE_SPLASH_ID', 'YOUR_ANDROID_FLUTTER_SPLASH_ID', 'YOUR_ANDROID_CUSTOM_SPLASH_ID'];
    final fallback = ios ? 'YOUR_IOS_SPLASH_ID' : 'YOUR_ANDROID_FALLBACK_SPLASH_ID';
    for (final (index, label) in labels.indexed) {
      final requestsBefore = calls
          .where((c) => c.method == 'showLaunch' || c.method == 'startLaunch')
          .length;
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byKey(Key(label == labels.last
          ? 'custom-launch-placement'
          : 'launch-demo-placement')));
      expect(field.controller!.text, expectedIds[index], reason: label);
      expect(field.decoration!.helperText, '留空使用默认广告位 $fallback');
      expect(
          calls.where(
              (c) => c.method == 'showLaunch' || c.method == 'startLaunch'),
          hasLength(requestsBefore),
          reason: 'opening the editor must not request ads');
      await tester.tap(find.byKey(Key(label == labels.last
          ? 'custom-launch-confirm'
          : 'launch-demo-confirm')));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    expect(
        calls
            .where((c) => c.method == 'showLaunch' || c.method == 'startLaunch')
            .map((c) => c.arguments['placementId'])
            .toList(),
        expectedIds);
    await tester.tap(find.byTooltip('诊断工具'));
    await tester.pumpAndSettle();
    expectEnabled(tester, false);
    enabled = true;
    await resume(tester);
    expectEnabled(tester, true);
    failRead = true;
    await resume(tester);
    expectEnabled(tester, false);
  },
      variant: const TargetPlatformVariant(
          {TargetPlatform.android, TargetPlatform.iOS}));

  testWidgets('mixed splash opens directly with the configured placement',
      (tester) async {
    enabled = true;
    await mount(tester, mixedSplashPlacementId: 'mixed-splash-test');
    await tester.ensureVisible(find.text('开屏自渲染'));
    await tester.tap(find.text('开屏自渲染'));
    await tester.pumpAndSettle();
    final launch = calls.singleWhere((call) => call.method == 'showLaunch');
    expect(launch.arguments['placementId'], 'mixed-splash-test');
    expect(launch.arguments['backgroundAsset'], isNotEmpty);
    expect(launch.arguments['logoAsset'], isNotEmpty);
    expect(launch.arguments['brandTitle'], 'iCam365');
  });

  testWidgets('mixed splash stays disabled without a configured placement',
      (tester) async {
    enabled = true;
    await mount(tester);
    final button = tester
        .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '开屏自渲染'));
    expect(button.onPressed, isNull);
  });

  testWidgets('local mixed splash placement enables the iPhone-style entry',
      (tester) async {
    enabled = true;
    localMixedPlacement = 'mixed-from-local-config';
    await mount(tester);
    final button = tester
        .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '开屏自渲染'));
    expect(button.onPressed, isNotNull);
    await tester.ensureVisible(find.text('开屏自渲染'));
    await tester.tap(find.text('开屏自渲染'));
    await tester.pumpAndSettle();
    final launch = calls.singleWhere((call) => call.method == 'showLaunch');
    expect(launch.arguments['placementId'], 'mixed-from-local-config');
  });

  testWidgets('local mode enables custom layout when embedding is unsupported',
      (tester) async {
    enabled = true;
    await mount(tester, embeddedSupported: false);
    final button = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, '自定义布局（需支持嵌入式开屏）'));
    expect(button.onPressed, isNotNull);
    await tester.ensureVisible(find.text('自定义布局（需支持嵌入式开屏）'));
    await tester.tap(find.text('自定义布局（需支持嵌入式开屏）'));
    await tester.pumpAndSettle();
    expect(find.text('自定义开屏配置'), findsOneWidget);
  });

  testWidgets('local mode alone does not bypass SDK readiness', (tester) async {
    enabled = true;
    await mount(tester, ready: false);
    expectEnabled(tester, false);
  });
}

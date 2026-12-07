import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads/tange_ads.dart';
import 'package:tange_ads_example/custom_launch_demo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  late List<Completer<Map<String, Object?>>> requests;
  late bool supported;

  setUp(() {
    calls = [];
    requests = [];
    supported = true;
    messenger.setMockMethodCallHandler(SystemChannels.platform_views,
        (call) async => call.method == 'create' ? 1 : null);
    messenger.setMockMethodCallHandler(TangeAds.channel, (call) async {
      calls.add(call);
      if (call.method == 'capabilities') {
        return {'embeddedSplash': supported};
      }
      if (call.method == 'startLaunch') {
        final request = Completer<Map<String, Object?>>();
        requests.add(request);
        return request.future;
      }
      if (call.method == 'showLaunch') return {'reason': 'closed'};
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(TangeAds.channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
  });

  testWidgets(
      'editing is inert; confirm loads selected layout once; back retains draft',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: CustomLaunchDemoPage()));
    expect(calls, isEmpty);
    expect(find.byType(TangeSplashView), findsNothing);
    await tester.enterText(
        find.byKey(const Key('custom-launch-placement')), ' custom-splash ');
    await tester.enterText(
        find.byKey(const Key('custom-launch-title')), '我的启动页');
    await tester.tap(find.byKey(const Key('custom-launch-show-logo')));
    await tester.tap(find.byKey(const Key('custom-launch-background')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('深色').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('顶部'));
    await tester.tap(find.text('顶部'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    final brandSwitch = find.byKey(const Key('custom-launch-show-brand'));
    await tester.ensureVisible(brandSwitch);
    await tester.tap(brandSwitch);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('custom-launch-brand-region')), findsNothing);
    expect(
        tester
            .widget<TextField>(find.byKey(const Key('custom-launch-title')))
            .enabled,
        isFalse);
    expect(calls, isEmpty);
    final confirm = tester
        .widget<FilledButton>(find.byKey(const Key('custom-launch-confirm')));
    confirm.onPressed!();
    confirm.onPressed!();
    await tester.pumpAndSettle();
    expect(requests, hasLength(1));
    final load = calls.singleWhere((call) => call.method == 'startLaunch');
    expect(load.arguments['placementId'], 'custom-splash');
    final preview = tester
        .widget<CustomLaunchPreviewPage>(find.byType(CustomLaunchPreviewPage));
    expect(preview.configuration.brandTitle, '我的启动页');
    expect(preview.configuration.background, LaunchBackground.dark);
    expect(preview.configuration.showLogo, isFalse);
    expect(preview.configuration.showBrandRegion, isFalse);
    expect(preview.configuration.brandAtTop, isTrue);
    expect(find.byKey(const Key('custom-launch-brand-region')), findsNothing);
    expect(tester.getSize(find.byType(TangeSplashView)), const Size(800, 1400));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(calls.where((call) => call.method == 'disposeLaunch'), hasLength(1));
    requests.single.complete({'reason': 'closed'});
    await tester.pumpAndSettle();
    expect(find.text('自定义开屏配置'), findsOneWidget);
    expect(find.text('我的启动页'), findsWidgets);
    expect(find.byType(TangeSplashView), findsNothing);
    expect(tester.widget<SwitchListTile>(brandSwitch).value, isFalse);
    await tester.ensureVisible(brandSwitch);
    await tester.tap(brandSwitch);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('custom-launch-brand-region')), findsOneWidget);
    expect(find.text('我的启动页'), findsNWidgets(2));
    expect(
        tester
            .widget<SwitchListTile>(
                find.byKey(const Key('custom-launch-show-logo')))
            .value,
        isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unsupported embedded platform falls back to fullscreen launch',
      (tester) async {
    supported = false;
    await tester.pumpWidget(const MaterialApp(home: CustomLaunchDemoPage()));
    await tester.tap(find.byKey(const Key('custom-launch-confirm')));
    await tester.pumpAndSettle();
    expect(calls.where((call) => call.method == 'startLaunch'), isEmpty);
    final launch = calls.singleWhere((call) => call.method == 'showLaunch');
    expect(launch.arguments['placementId'], 'YOUR_IOS_SPLASH_ID');
    expect(launch.arguments['brandTitle'], 'iCam365');
    expect(launch.arguments['logoAsset'], isNotNull);
    expect(find.byType(CustomLaunchDemoPage), findsOneWidget);
    for (final (input, expected) in [
      ('   ', 'YOUR_IOS_SPLASH_ID'),
      (' other-ios-placement ', 'other-ios-placement'),
    ]) {
      await tester.enterText(
          find.byKey(const Key('custom-launch-placement')), input);
      await tester.tap(find.byKey(const Key('custom-launch-confirm')));
      await tester.pumpAndSettle();
      final request = calls.lastWhere((call) => call.method == 'showLaunch');
      expect(request.arguments['placementId'], expected);
    }
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets(
      'failed preview returns result; blank ID uses shared fallback on each view',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CustomLaunchDemoPage()));
    expect(
        tester
            .widget<TextField>(find.byKey(const Key('custom-launch-placement')))
            .controller!
            .text,
        'YOUR_ANDROID_CUSTOM_SPLASH_ID');
    await tester.enterText(
        find.byKey(const Key('custom-launch-placement')), '');
    await tester.tap(find.byKey(const Key('custom-launch-confirm')));
    await tester.pumpAndSettle();
    final first = calls.singleWhere((call) => call.method == 'startLaunch');
    expect(first.arguments['placementId'], 'YOUR_ANDROID_FALLBACK_SPLASH_ID');
    requests.first.complete({'reason': 'load_timeout'});
    await tester.pumpAndSettle();
    expect(find.byType(CustomLaunchPreviewPage), findsNothing);
    expect(find.byType(CustomLaunchDemoPage), findsOneWidget);
    await tester.tap(find.byKey(const Key('custom-launch-confirm')));
    await tester.pumpAndSettle();
    final loads = calls.where((call) => call.method == 'startLaunch').toList();
    expect(loads, hasLength(2));
    expect(loads.last.arguments['placementId'], 'YOUR_ANDROID_FALLBACK_SPLASH_ID');
    expect(loads.last.arguments['viewId'], isNot(first.arguments['viewId']));
    requests.last.complete({'reason': 'closed'});
    await tester.pumpAndSettle();
    expect(find.byType(CustomLaunchDemoPage), findsOneWidget);
    expect(calls.where((call) => call.method == 'disposeLaunch'), hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'maximum layout controls preserve channel ad area including system bars',
      (tester) async {
    const screen = Size(412, 924);
    await tester.binding.setSurfaceSize(screen);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: const EdgeInsets.only(top: 58, bottom: 24),
          viewPadding: const EdgeInsets.only(top: 58, bottom: 24),
        ),
        child: child!,
      ),
      home: const CustomLaunchDemoPage(),
    ));
    final padding = find.byKey(const Key('custom-launch-ad-padding'));
    await tester.scrollUntilVisible(padding, 250,
        scrollable: find.byType(Scrollable).first);
    final paddingSlider = tester.widget<Slider>(padding);
    paddingSlider.onChanged!(paddingSlider.max);
    await tester.pump();
    final height = tester
        .widget<Slider>(find.byKey(const Key('custom-launch-brand-height')));
    height.onChanged!(height.max);
    await tester.pump();
    await tester.tap(find.byKey(const Key('custom-launch-confirm')));
    await tester.pumpAndSettle();
    final size = tester.getSize(find.byType(TangeSplashView));
    expect(size.width * size.height / (screen.width * screen.height),
        greaterThan(.8));
    requests.single.complete({'reason': 'closed'});
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'unsupported platform stays in editor; small screen and large text fit',
      (tester) async {
    supported = false;
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(1.6)),
        child: child!,
      ),
      home: const CustomLaunchDemoPage(),
    ));
    await tester.tap(find.byKey(const Key('custom-launch-confirm')));
    await tester.pumpAndSettle();
    expect(find.byType(CustomLaunchDemoPage), findsOneWidget);
    expect(find.byType(TangeSplashView), findsNothing);
    expect(requests, isEmpty);
    expect(tester.takeException(), isNull);
  });
}

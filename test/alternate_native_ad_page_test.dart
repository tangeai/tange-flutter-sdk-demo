import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads/tange_ads.dart';
import 'package:tange_ads_example/ad_demo.dart';
import 'package:tange_ads_example/app/auth_api.dart';
import 'package:tange_ads_example/app/device_api.dart';
import 'package:tange_ads_example/app/alternate_native_ad_page.dart';
import 'package:tange_ads_example/app_configuration.dart';

class _DeviceApi extends DemoDeviceApi {
  @override
  Future<DevicePage> fetch(HostSession session,
          {int offset = 0,
          int limit = 20,
          void Function(DevicePage)? onUpdate}) async =>
      const DevicePage([], 0, 0);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final nativeCalls = <MethodCall>[];
  final nativeChannels = <String>[];

  final configuration = DemoAppConfiguration.preset(DemoApiEnvironment.test);
  final session = HostSession(
      userId: '42',
      token: 'fixture-token',
      nickname: '',
      configuration: configuration);

  setUp(() {
    nativeCalls.clear();
    nativeChannels.clear();
    messenger.setMockMethodCallHandler(TangeAds.channel, (_) async => null);
    messenger.setMockMethodCallHandler(SystemChannels.platform_views,
        (call) async {
      if (call.method == 'create') {
        final id = (call.arguments as Map)['id'] as int;
        final channelName = 'com.tange.ads/native/$id';
        nativeChannels.add(channelName);
        messenger.setMockMethodCallHandler(MethodChannel(channelName),
            (nativeCall) async {
          nativeCalls.add(nativeCall);
          return null;
        });
        return id;
      }
      if (call.method == 'resize') {
        final args = call.arguments as Map;
        return {'width': args['width'], 'height': args['height']};
      }
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(TangeAds.channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    for (final channel in nativeChannels) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), null);
    }
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('empty list opens native entry on $platform and refreshes',
        (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      final isIOS = platform == TargetPlatform.iOS;
      final placement = isIOS ? 'YOUR_IOS_NATIVE_ID' : 'YOUR_ANDROID_NATIVE_ID';
      try {
        await tester.pumpWidget(MaterialApp(
          home: DemoApp(
            config: ColdStartDemoConfig(
                enabled: false,
                consentAccepted: true,
                environment: configuration.environment,
                appId: configuration.appId,
                openApiHost: configuration.openApiHost,
                packageName: configuration.packageName,
                userId: 42,
                token: 'fixture-token'),
            initiallyConsented: true,
            initiallyReady: true,
            initializeOnEntry: false,
            session: session,
            deviceApi: _DeviceApi(),
          ),
        ));
        await tester.pumpAndSettle();

        expect(find.text('0 台'), findsOneWidget);
        expect(find.byKey(const Key('alternate-native-entry')), findsOneWidget);
        expect(find.byTooltip('第二原生广告'), findsOneWidget);
        await tester.tap(find.byKey(const Key('alternate-native-entry')));
        await tester.pumpAndSettle();

        expect(find.text('第二原生广告验证'), findsOneWidget);
        expect(find.text('广告位：$placement'), findsOneWidget);
        expect(find.text('自渲染样式：左图右文'), findsOneWidget);
        final ad = tester.widget<TangeNativeAdView>(
            find.byKey(const Key('alternate-native-ad')));
        expect(ad.placementId, placement);
        expect(ad.template, const TangeNativeTemplateSpec());

        final alternateLoads = nativeCalls.where((call) =>
            call.method == 'load' &&
            call.arguments['placementId'] == placement &&
            call.arguments['style'] == 'image_left_title_right');
        expect(alternateLoads, hasLength(1));
        expect(
            alternateLoads.single.arguments['style'], 'image_left_title_right');

        await tester.tap(find.byKey(const Key('alternate-native-refresh')));
        await tester.pumpAndSettle();
        expect(
            nativeCalls.where((call) =>
                call.method == 'load' &&
                call.arguments['placementId'] == placement &&
                call.arguments['style'] == 'image_left_title_right'),
            hasLength(2));
        final thirdEntry = find.widgetWithText(ListTile, '第三原生广告验证');
        await tester.tap(thirdEntry);
        await tester.pumpAndSettle();
        expect(find.widgetWithText(AppBar, '第三原生广告验证'), findsOneWidget);
        final thirdLoads = nativeCalls.where((call) =>
            call.method == 'load' &&
            call.arguments['placementId'] == placement &&
            call.arguments['style'] == 'title_top_image_bottom' &&
            !(call.arguments as Map).containsKey('template'));
        expect(thirdLoads, hasLength(1));
        await tester.tap(find.byTooltip('刷新广告'));
        await tester.pumpAndSettle();
        expect(thirdLoads, hasLength(2));
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.widgetWithText(AppBar, '第二原生广告验证'), findsOneWidget);
        expect(alternateLoads, hasLength(2));
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('0 台'), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }
  testWidgets('native entry stays disabled before SDK readiness',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: DemoApp(
        config: ColdStartDemoConfig(
            enabled: false,
            consentAccepted: false,
            environment: configuration.environment,
            appId: configuration.appId,
            openApiHost: configuration.openApiHost,
            packageName: configuration.packageName),
        initializeOnEntry: false,
        session: session,
        deviceApi: _DeviceApi(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('0 台'), findsOneWidget);
    expect(
        tester
            .widget<IconButton>(find.byKey(const Key('alternate-native-entry')))
            .onPressed,
        isNull);
    expect(find.byType(AlternateNativeAdPage), findsNothing);
  });
  testWidgets('examples are drafts, invalid edits keep ad, apply reloads once',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await tester.pumpWidget(const MaterialApp(
          home: AlternateNativeAdPage(placementId: 'second-native')));
      await tester.pumpAndSettle();
      int loads() => nativeCalls.where((c) => c.method == 'load').length;
      Future<void> visibleTap(String key) async {
        final finder = find.byKey(Key(key));
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Future<void> edit(String field, String value) async {
        final finder = find.byKey(Key('native-template-$field'));
        await tester.ensureVisible(finder);
        await tester.enterText(finder, value);
        await tester.pumpAndSettle();
      }

      expect(loads(), 1);
      await visibleTap('native-template-pick-color');
      await visibleTap('native-color-swatch-薄荷');
      await visibleTap('native-color-confirm');
      expect(loads(), 1, reason: 'color picker only updates the draft');
      expect(
          tester
              .widget<TextField>(
                  find.byKey(const Key('native-template-backgroundColor')))
              .controller!
              .text,
          '0xFFE8F5E9');
      await visibleTap('native-template-apply');
      expect(loads(), 2);
      expect(
          nativeCalls.lastWhere((c) => c.method == 'load').arguments['template']
              ['backgroundColor'],
          0xFFE8F5E9);
      await edit('height', '80');
      await visibleTap('native-template-apply');
      expect(find.byKey(const Key('native-template-error')), findsOneWidget);
      expect(loads(), 2);
      await edit('height', '180');
      await edit('backgroundColor', 'wrong');
      await visibleTap('native-template-apply');
      expect(loads(), 2);
      await edit('backgroundColor', '0xFFF2F7FF');
      await edit('paddingLeft', '7');
      await edit('titleMaxLines', '1.5');
      await visibleTap('native-template-apply');
      expect(loads(), 2);
      await edit('titleMaxLines', '1');
      await visibleTap('native-template-showIcon');
      await visibleTap('native-template-apply');
      expect(find.byKey(const Key('native-template-error')), findsNothing);
      expect(loads(), 3);
      final custom = nativeCalls
          .lastWhere((c) => c.method == 'load')
          .arguments['template'] as Map;
      expect(custom['height'], 180.0);
      expect(custom['padding']['left'], 7.0);
      expect(custom['showIcon'], false);
      expect(custom['backgroundColor'], 0xFFF2F7FF);
      var count = 3;
      for (final preset in ['上图下文', '紧凑卡片', '大字宽图卡片', '默认横向卡片']) {
        await visibleTap('native-template-preset');
        await tester.tap(find.text(preset).last);
        await tester.pumpAndSettle();
        expect(loads(), count,
            reason: 'selecting a preset only edits the draft');
        await visibleTap('native-template-apply');
        expect(find.byKey(const Key('native-template-error')), findsNothing);
        expect(loads(), ++count);
      }
      // Confirming unchanged parameters is an explicit new ad request too.
      await visibleTap('native-template-apply');
      expect(loads(), ++count);
      expect(nativeCalls.where((c) => c.method == 'dispose'), isEmpty,
          reason: 'scrolling the editor must not dispose and reload the ad');
    } finally {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tange_ads/tange_ads.dart';
import 'package:tange_ads_example/app_configuration.dart';
import 'package:tange_ads_example/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, null);
  });

  testWidgets('example does not initialize ads before consent', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: DemoApp()));
    expect(find.text('Tange 广告 SDK'), findsOneWidget);
    final button =
        tester.widget<FilledButton>(find.widgetWithText(FilledButton, '初始化'));
    expect(button.onPressed, isNull);
  });

  test('app configuration defaults to the test environment', () async {
    final configuration = await DemoAppConfigurationStore.load();

    expect(configuration.environment, DemoApiEnvironment.test);
    expect(configuration.appId, 'YOUR_TEST_APP_ID');
    expect(configuration.packageName, 'com.tange365.icam365');
    expect(configuration.openApiHost, 'https://openapi-test.tange365.com');
  });

  test('app configuration persists production and custom identity', () async {
    await DemoAppConfigurationStore.save(const DemoAppConfiguration(
      environment: DemoApiEnvironment.production,
      appId: 'custom-app-id',
      packageName: 'com.example.custom',
    ));

    final configuration = await DemoAppConfigurationStore.load();
    expect(configuration.environment, DemoApiEnvironment.production);
    expect(configuration.appId, 'custom-app-id');
    expect(configuration.packageName, 'com.example.custom');
    expect(configuration.openApiHost, 'https://openapi-cn01.tange365.com');
  });

  testWidgets('environment selection applies the matching app preset',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: DemoAppConfigurationPage(
        initialConfiguration:
            DemoAppConfiguration.preset(DemoApiEnvironment.test),
      ),
    ));

    expect(find.text('应用配置'), findsOneWidget);
    expect(find.text('测试环境'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text,
      'YOUR_TEST_APP_ID',
    );

    await tester.tap(find.text('正式环境'));
    await tester.pump();

    expect(
      tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text,
      'YOUR_PRODUCTION_APP_ID',
    );
    expect(
      tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
      'com.tange365.icam365',
    );
    expect(find.textContaining('openapi-cn01.tange365.com'), findsOneWidget);
  });

  testWidgets('Android cold start embeds splash in the existing page',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final systemModes = <Object?>[];
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemChrome.setEnabledSystemUIMode') {
          systemModes.add(call.arguments);
        }
        return null;
      });
      addTearDown(() =>
          messenger.setMockMethodCallHandler(SystemChannels.platform, null));
      messenger.setMockMethodCallHandler(SystemChannels.platform_views,
          (call) async => call.method == 'create' ? 1 : null);
      addTearDown(() => messenger.setMockMethodCallHandler(
          SystemChannels.platform_views, null));
      final calls = <MethodCall>[];
      final coldResult = Completer<Map<String, String>>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(TangeAds.channel, (call) async {
        calls.add(call);
        switch (call.method) {
          case 'capabilities':
            return {'embeddedSplash': true, 'fullscreenSplash': true};
          case 'startLaunch':
            return coldResult.future;
          default:
            return null;
        }
      });

      await tester.pumpWidget(const MaterialApp(
        home: ColdStartDemo(
          config: ColdStartDemoConfig(
            enabled: true,
            consentAccepted: true,
            appId: 'test-app-id',
          ),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(calls.map((call) => call.method),
          ['initialize', 'capabilities', 'startLaunch']);
      expect(find.byType(TangeSplashView), findsOneWidget);
      expect(systemModes, ['SystemUiMode.immersiveSticky']);
      coldResult.complete({'reason': 'closed'});
      await tester.pumpAndSettle();

      expect(
        calls.map((call) => call.method),
        orderedEquals([
          'initialize',
          'capabilities',
          'startLaunch',
          'disposeLaunch',
          'setHotStartAllowed',
          'enableHotStart'
        ]),
      );
      expect(
        (calls.first.arguments as Map<Object?, Object?>)['consentAccepted'],
        isNull,
      );
      expect(
        (calls.first.arguments as Map<Object?, Object?>)['packageName'],
        'com.tange365.icam365',
      );
      expect(calls.first.arguments as Map<Object?, Object?>,
          isNot(contains('token')));
      expect(
        calls.first.arguments as Map<Object?, Object?>,
        isNot(contains('placements')),
      );
      expect(
        (calls.singleWhere((c) => c.method == 'startLaunch').arguments
            as Map<Object?, Object?>)['coldStart'],
        isTrue,
      );
      expect(
        calls.singleWhere((c) => c.method == 'startLaunch').arguments
            as Map<Object?, Object?>,
        isNot(contains('placementId')),
      );
      expect(calls.last.arguments['minimumBackgroundMs'], 3000);
      expect(systemModes,
          ['SystemUiMode.immersiveSticky', 'SystemUiMode.edgeToEdge']);
      expect(find.text('普通页面默认开启热启；屏蔽页面退出后自动恢复'), findsOneWidget);
      expect(find.text('冷启动广告完成：closed'), findsOneWidget);
      final launchButton = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'SDK 原生全屏开屏'),
      );
      expect(launchButton.onPressed, isNull,
          reason: 'manual demo requires the native local-config switch');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('cold start never touches native SDK without consent',
      (tester) async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, (call) async {
      calls.add(call);
      return null;
    });

    await tester.pumpWidget(const MaterialApp(
      home: ColdStartDemo(
        config: ColdStartDemoConfig(
          enabled: true,
          consentAccepted: false,
          appId: 'test-app-id',
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(calls, isEmpty);
    expect(find.textContaining('需要用户明确同意隐私政策'), findsOneWidget);
    final initializeButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '初始化'),
    );
    expect(initializeButton.onPressed, isNull);
  });
}

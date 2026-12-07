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

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    for (final name in [
      'com.tange.ads/logs',
      'com.tange365.icam365/demo_session'
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(name), null);
    }
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, null);
  });

  test('legacy preferences still load and new saves keep all fields together',
      () async {
    SharedPreferences.setMockInitialValues({
      'tange_demo_api_environment': 'production',
      'tange_demo_app_id': ' old-app ',
      'tange_demo_package_name': ' com.example.old ',
    });
    final old = await DemoAppConfigurationStore.load();
    expect(old.environment, DemoApiEnvironment.production);
    expect(old.appId, 'old-app');
    expect(old.packageName, 'com.example.old');
    final test = DemoAppConfiguration.preset(DemoApiEnvironment.test);
    await DemoAppConfigurationStore.save(test);
    expect(await DemoAppConfigurationStore.load(), test);
  });

  test('blank identity is rejected without overwriting saved values', () async {
    final production =
        DemoAppConfiguration.preset(DemoApiEnvironment.production);
    await DemoAppConfigurationStore.save(production);
    await expectLater(
      DemoAppConfigurationStore.save(const DemoAppConfiguration(
        environment: DemoApiEnvironment.test,
        appId: ' ',
        packageName: 'com.example.custom',
      )),
      throwsArgumentError,
    );
    expect(await DemoAppConfigurationStore.load(), production);
  });

  test('invalid saved values fall back to the test preset', () async {
    SharedPreferences.setMockInitialValues({
      'tange_demo_api_environment': 'unknown',
      'tange_demo_app_id': ' ',
      'tange_demo_package_name': '',
    });
    expect(await DemoAppConfigurationStore.load(),
        DemoAppConfiguration.preset(DemoApiEnvironment.test));
  });

  testWidgets('standalone demo reloads host after changed settings',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      for (final name in [
        'com.tange.ads/logs',
        'com.tange365.icam365/demo_session'
      ]) {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(MethodChannel(name), (_) async => null);
      }
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(TangeAds.channel, (call) async {
        calls.add(call);
        if (call.method == 'capabilities') return {'embeddedSplash': true};
        return null;
      });
      await tester.pumpWidget(const MaterialApp(home: DemoApp()));
      await tester.tap(find.byTooltip('应用配置'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('正式环境'));
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(0), 'custom-app');
      await tester.enterText(
          find.byType(TextField).at(1), 'com.example.custom');
      await tester.ensureVisible(find.text('保存配置'));
      await tester.tap(find.text('保存配置'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('请重新启动应用'), findsNothing);
      expect(find.text('欢迎登录'), findsOneWidget);
      expect(
          calls.where((call) => call.method == 'resetForConfigurationChange'),
          hasLength(1));
      expect(find.text('初始化'), findsNothing);
      expect(calls.where((call) => call.method == 'initialize'), isEmpty);
      final saved = await DemoAppConfigurationStore.load();
      expect(saved.appId, 'custom-app');
      expect(saved.packageName, 'com.example.custom');
      expect(saved.environment, DemoApiEnvironment.production);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('cold start uses saved environment before initializing',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await DemoAppConfigurationStore.save(const DemoAppConfiguration(
        environment: DemoApiEnvironment.production,
        appId: 'saved-app',
        packageName: 'com.example.saved',
      ));
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(TangeAds.channel, (call) async {
        calls.add(call);
        if (call.method == 'capabilities') return {'embeddedSplash': false};
        if (call.method == 'showLaunch') return {'reason': 'closed'};
        return null;
      });
      final config = const ColdStartDemoConfig(
        enabled: true,
        consentAccepted: true,
      ).withAppConfiguration(await DemoAppConfigurationStore.load());
      await tester.pumpWidget(MaterialApp(home: ColdStartDemo(config: config)));
      await tester.pumpAndSettle();
      final options = calls.first.arguments as Map<Object?, Object?>;
      expect(options['appId'], 'saved-app');
      expect(options['packageName'], 'com.example.saved');
      expect(options, isNot(contains('openApiHost')));
      expect(options['environment'], 'production');
      expect(options['testMode'], isFalse);
      expect(find.text('冷启动广告完成：closed'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

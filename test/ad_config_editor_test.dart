import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tange_ads/tange_ads.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const remote =
      '{"ok":1,"code":200,"data":{"globalAdSwitch":0,"unknown":"retained"}}';
  final calls = <MethodCall>[];
  String? local;
  bool rejectSave = false;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls.clear();
    local = null;
    rejectSave = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, (call) async {
      calls.add(call);
      if (call.method == 'setAdConfigOverride') {
        if (rejectSave) {
          throw PlatformException(
              code: 'invalid_config', message: 'Missing platform appId');
        }
        local = call.arguments['json'] as String;
      }
      if (call.method == 'clearAdConfigOverride') local = null;
      return {
        'remoteJson': remote,
        'remoteUpdatedAtMs': 1700000000000,
        if (local != null) 'localJson': local,
        if (local != null) 'localUpdatedAtMs': 1700000001000
      };
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, null);
  });
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
        home: const Scaffold(
            body: SingleChildScrollView(
                child: AdConfigCacheSection(
                    scope: TangeAdConfigScope(
                        openApiHost: 'https://openapi-cn01.tange365.com',
                        appId: 'YOUR_PRODUCTION_APP_ID',
                        packageName: 'com.tange365.icam365',
                        userId: 42),
                    identityDescription: 'SDK 诊断配置')))));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('ad-config-edit')));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'shows scoped response, saves validated local JSON and restores remote',
      (tester) async {
    await open(tester);
    expect(find.text('广告配置缓存'), findsOneWidget);
    expect(calls.single.method, 'getAdConfigCache');
    expect(calls.single.arguments['userId'], 42);
    await tester.tap(find.byKey(const Key('ad-config-edit')));
    await tester.pumpAndSettle();
    expect(find.byType(AdConfigEditorPage), findsOneWidget);
    expect(
        tester
            .widget<TextField>(find.byKey(const Key('ad-config-json')))
            .controller!
            .text,
        contains('unknown'));
    await tester.enterText(find.byKey(const Key('ad-config-json')),
        '{"globalAdSwitch":0,"extra":42}');
    await tester.tap(find.byKey(const Key('ad-config-save')));
    await tester.pumpAndSettle();
    expect(find.byType(AdConfigEditorPage), findsNothing);
    expect(local, contains('"extra":42'));
    expect(find.text('下次启动：使用本地修改'), findsOneWidget);
    expect(find.text('最近接口返回（只读）'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('ad-config-restore')));
    await tester.tap(find.byKey(const Key('ad-config-restore')));
    await tester.pumpAndSettle();
    expect(local, isNull);
    expect(find.text('下次启动：优先缓存，后台更新'), findsOneWidget);
    expect(calls.map((c) => c.method),
        ['getAdConfigCache', 'setAdConfigOverride', 'clearAdConfigOverride']);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });
  testWidgets('invalid input and native validation errors preserve the draft',
      (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('ad-config-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('ad-config-json')), '{}');
    await tester.tap(find.byKey(const Key('ad-config-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('缺少 globalAdSwitch'), findsOneWidget);
    expect(calls.where((c) => c.method == 'setAdConfigOverride'), isEmpty);
    rejectSave = true;
    await tester.enterText(
        find.byKey(const Key('ad-config-json')), '{"globalAdSwitch":1}');
    await tester.tap(find.byKey(const Key('ad-config-save')));
    await tester.pumpAndSettle();
    expect(find.text('Missing platform appId'), findsOneWidget);
    expect(local, isNull);
    expect(
        tester
            .widget<TextField>(find.byKey(const Key('ad-config-json')))
            .controller!
            .text,
        '{"globalAdSwitch":1}');
  });
}

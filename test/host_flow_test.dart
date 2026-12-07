import 'support/app_info.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart'
    show AlertDialog, Key, SizedBox, TextField, TextFormField;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tange_ads/tange_ads.dart';
import 'package:tange_ads_example/ad_demo.dart' show ColdStartDemo;
import 'package:tange_ads_example/app/auth_api.dart';
import 'package:tange_ads_example/app/device_api.dart';
import 'package:tange_ads_example/app/demo_host.dart';
import 'package:tange_ads_example/app/login_page.dart';
import 'package:tange_ads_example/app/login_credentials.dart';
import 'package:tange_ads_example/app/login_account_store.dart';
import 'package:tange_ads_example/app/launch_branding.dart';
import 'package:tange_ads_example/app/session_store.dart';
import 'package:tange_ads_example/app_configuration.dart';

class MemoryVault extends HostSessionStore {
  bool consent = false;
  bool rejectWrites = false;
  SavedHostLogin? saved;
  bool rejectReads = false;
  bool rejectClear = false;
  @override
  Future<bool> hasConsent() async => consent;
  @override
  Future<void> acceptConsent() async {
    consent = true;
  }

  @override
  Future<SavedHostLogin?> read() async {
    if (rejectReads) throw PlatformException(code: 'locked');
    return saved;
  }

  @override
  Future<void> save(HostSession value,
      {HostLoginCredentials? credentials}) async {
    if (rejectWrites) throw PlatformException(code: 'locked');
    saved = SavedHostLogin(session: value, credentials: credentials);
  }

  @override
  Future<void> clear() async {
    if (rejectClear) throw PlatformException(code: 'locked');
    saved = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(mockInstalledAppInfo);
  final adCalls = <MethodCall>[];
  final configuration = DemoAppConfiguration.preset(DemoApiEnvironment.test);
  SavedHostLogin savedLogin({DemoAppConfiguration? config}) => SavedHostLogin(
      session: HostSession(
          userId: '42',
          token: 'cached-token',
          nickname: '',
          configuration: config ?? configuration),
      credentials: const HostLoginCredentials(
          username: 'saved@example.com',
          password: ' saved-only-password ',
          areaCode: '44'));
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    adCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('com.tange365.icam365/demo_push'),
            (_) async => null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('com.tange.ads/logs'), (_) async => null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, (call) async {
      adCalls.add(call);
      if (call.method == 'prepareServices' ||
          call.method == 'getCachedServices') {
        return {
          'open_api': call.arguments['environment'] == 'test'
              ? 'https://discovered.test'
              : 'https://discovered.prod',
          'api': 'https://business.test',
          'source': 'ep'
        };
      }
      if (call.method == 'capabilities') return {'embeddedSplash': false};
      if (call.method == 'showLaunch') return {'reason': 'closed'};
      return null;
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('com.tange365.icam365/demo_navigation'), null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('com.tange.ads/logs'), null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, null);
  });
  IcamAuthApi api({bool success = true, void Function()? onRequest}) =>
      IcamAuthApi(
        client: MockClient((request) async {
          if (request.url.path == '/v2/auth/token') {
            return http.Response(
                jsonEncode({
                  'ok': 1,
                  'code': 200,
                  'data': {'user_id': 42}
                }),
                200);
          }
          onRequest?.call();
          return http.Response(
              jsonEncode(success
                  ? {
                      'ok': 1,
                      'data': {
                        'id': '42',
                        'token': 'test-only-token',
                        'nickname': 'Demo account'
                      }
                    }
                  : {'ok': 0, 'msg': '账号或密码错误'}),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'});
        }),
      );
  Future<void> start(WidgetTester tester, MemoryVault vault, IcamAuthApi api,
      {DemoDeviceApi? deviceApi}) async {
    await tester.pumpWidget(DemoHostApp(
        api: api,
        deviceApi: deviceApi,
        store: vault,
        minimumLaunchDuration: Duration.zero));
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.enterText(
        find.byKey(const Key('login-account')), 'demo@example.com');
    await tester.enterText(
        find.byKey(const Key('login-password')), 'test-only-password');
    await tester.ensureVisible(find.byKey(const Key('login-submit')));
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
  }

  testWidgets('login page is usable while EP and advertising remain pending',
      (tester) async {
    final ep = Completer<Map<String, Object>>();
    final initialized = Completer<void>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, (call) async {
      adCalls.add(call);
      if (call.method == 'getCachedServices') {
        return {
          'open_api': 'https://cached.test',
          'api': 'https://api.test',
          'source': 'cache'
        };
      }
      if (call.method == 'prepareServices') return ep.future;
      if (call.method == 'initialize') await initialized.future;
      return null;
    });
    final vault = MemoryVault()..consent = true;
    await tester.pumpWidget(DemoHostApp(
        api: api(), store: vault, minimumLaunchDuration: Duration.zero));
    await tester.pumpAndSettle();
    expect(find.byType(HostLoginPage), findsOneWidget);
    await tester.enterText(
        find.byKey(const Key('login-account')), 'visible@example.com');
    expect(find.text('visible@example.com'), findsOneWidget);
    expect(adCalls.map((call) => call.method), [
      'getCachedServices',
      'prepareServices',
      'updateUserInfo',
      'initialize'
    ]);
    ep.complete({
      'open_api': 'https://fresh.test',
      'api': 'https://api.test',
      'source': 'ep'
    });
    initialized.complete();
    await tester.pumpAndSettle();
    expect(find.byType(HostLoginPage), findsOneWidget);
  });

  testWidgets(
      'login keeps the fresh EP host when guest initialization finishes later',
      (tester) async {
    final ep = Completer<Map<String, Object>>();
    final initialized = Completer<void>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, (call) async {
      adCalls.add(call);
      if (call.method == 'getCachedServices') {
        return {
          'open_api': 'https://cached.test',
          'api': 'https://api.test',
          'source': 'cache'
        };
      }
      if (call.method == 'prepareServices') return ep.future;
      if (call.method == 'initialize') await initialized.future;
      if (call.method == 'capabilities') return {'embeddedSplash': false};
      return null;
    });
    await start(tester, MemoryVault()..consent = true, api());
    await tester.enterText(
        find.byKey(const Key('login-account')), 'demo@example.com');
    await tester.enterText(
        find.byKey(const Key('login-password')), 'test-only-password');
    await tester.ensureVisible(find.byKey(const Key('login-submit')));
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
        adCalls.where((call) => call.method == 'updateUserInfo'), hasLength(1));
    ep.complete({
      'open_api': 'https://fresh.test',
      'api': 'https://api.test',
      'source': 'ep'
    });
    await tester.pump(const Duration(milliseconds: 100));
    initialized.complete();
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<ColdStartDemo>(find.byType(ColdStartDemo))
            .session!
            .configuration
            .openApiHost,
        'https://fresh.test');
    expect(adCalls.where((call) => call.method == 'initialize'), hasLength(1));
  });

  testWidgets(
      'fresh install launches then gates login and ads behind explicit consent',
      (tester) async {
    final vault = MemoryVault()..saved = savedLogin();
    var requests = 0;
    await tester.pumpWidget(DemoHostApp(
        api: api(onRequest: () => requests++),
        store: vault,
        minimumLaunchDuration: const Duration(milliseconds: 100)));
    expect(find.byType(HostLaunchPage), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('用户协议与隐私政策'), findsOneWidget);
    expect(vault.saved, isNull);
    expect(adCalls, isEmpty);
    expect(requests, 0);
    await tester.tap(find.text('不同意'));
    await tester.pumpAndSettle();
    await submit(tester);
    expect(find.text('用户协议与隐私政策'), findsOneWidget);
    expect(requests, 0);
    expect(adCalls, isEmpty);
  });

  testWidgets(
      'consent initializes guest ads; login and logout only update identity',
      (tester) async {
    final vault = MemoryVault();
    await start(tester, vault, api());
    await tester.tap(find.text('同意并继续'));
    await tester.pumpAndSettle();
    expect(vault.consent, isTrue);
    expect(find.text('欢迎登录'), findsOneWidget);
    final options =
        adCalls.singleWhere((c) => c.method == 'initialize').arguments as Map;
    expect(options['userId'], 0);
    expect(options, isNot(contains('token')));
    expect(adCalls.where((c) => c.method == 'enableHotStart'), isEmpty);
    expect(adCalls.where((c) => c.method == 'showLaunch'), isEmpty);
    await submit(tester);
    expect(find.text('设备列表'), findsOneWidget);
    expect(vault.saved?.session.userId, '42');
    expect(vault.saved?.credentials?.username, 'demo@example.com');
    expect(vault.saved?.credentials?.password, 'test-only-password');
    expect(vault.saved?.credentials?.areaCode, '86');
    expect(adCalls.first.method, 'getCachedServices');
    expect(adCalls.lastWhere((c) => c.method == 'updateUserInfo').arguments,
        {'userId': 42, 'token': 'test-only-token'});
    expect(adCalls.where((c) => c.method == 'showLaunch'), isEmpty);
    expect(adCalls.where((c) => c.method == 'initialize'), hasLength(1));
    expect(options, isNot(contains('consentAccepted')));
    expect(options, isNot(contains('openApiHost')));
    expect(options['environment'], 'test');
    await tester.tap(find.byTooltip('退出登录'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(vault.saved, isNotNull);
    expect(adCalls.lastWhere((c) => c.method == 'updateUserInfo').arguments,
        {'userId': 42, 'token': 'test-only-token'});
    await tester.tap(find.text('确认退出'));
    await tester.pumpAndSettle();
    expect(vault.saved, isNull);
    expect(find.text('欢迎登录'), findsOneWidget);
    expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('login-account')))
            .controller!
            .text,
        'demo@example.com');
    expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('login-password')))
            .controller!
            .text,
        isEmpty);
    expect(find.text('用户协议与隐私政策'), findsNothing);
    expect(adCalls.any((c) => c.method == 'disableHotStart'), isTrue);
    final clearedIdentity =
        adCalls.lastWhere((c) => c.method == 'updateUserInfo');
    expect(clearedIdentity.arguments, {'userId': 0, 'token': ''});
    expect(adCalls.where((c) => c.method == 'enableHotStart'), hasLength(1));
    await submit(tester);
    expect(find.text('设备列表'), findsOneWidget);
    expect(adCalls.where((c) => c.method == 'initialize'), hasLength(1));
    expect(adCalls.lastWhere((c) => c.method == 'updateUserInfo').arguments,
        {'userId': 42, 'token': 'test-only-token'});
  });

  testWidgets('successful account survives logout and a fresh host lifetime',
      (tester) async {
    final vault = MemoryVault()..consent = true;
    await start(tester, vault, api());
    await submit(tester);
    await tester.tap(find.byTooltip('退出登录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认退出'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await start(tester, vault, api());
    expect(find.text('欢迎登录'), findsOneWidget);
    expect(vault.saved, isNull);
    expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('login-account')))
            .controller!
            .text,
        'demo@example.com');
    expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('login-password')))
            .controller!
            .text,
        isEmpty);
    final preferences = await SharedPreferences.getInstance();
    final hint = preferences.getString(preferences
        .getKeys()
        .singleWhere((key) => key.startsWith('tange_demo_last_account_v1:')))!;
    expect(
        jsonDecode(hint), {'username': 'demo@example.com', 'areaCode': '86'});
  });

  for (final failure in ['password', 'token', 'session_save']) {
    testWidgets('$failure failure cannot replace the last successful account',
        (tester) async {
      await LoginAccountStore.save(
          configuration,
          const RememberedLoginAccount(
              username: 'previous@example.com', areaCode: '44'));
      final vault = MemoryVault()..consent = true;
      final auth = failure == 'token'
          ? IcamAuthApi(client: MockClient((request) async {
              if (request.url.path == '/v2/auth/token') {
                return http.Response('', 401);
              }
              return http.Response(
                  jsonEncode({
                    'ok': 1,
                    'data': {'id': '42', 'token': 'test-token', 'nickname': ''}
                  }),
                  200);
            }))
          : api(success: failure != 'password');
      await start(tester, vault, auth);
      vault.rejectWrites = failure == 'session_save';
      await submit(tester);
      expect(find.text('设备列表'), findsNothing);
      expect((await LoginAccountStore.read(configuration))!.username,
          'previous@example.com');
      await tester.pumpWidget(const SizedBox());
      vault.rejectWrites = false;
      await start(tester, vault, api());
      expect(
          tester
              .widget<TextFormField>(find.byKey(const Key('login-account')))
              .controller!
              .text,
          'previous@example.com');
    });
  }

  testWidgets(
      'wrong credentials keep guest ads ready without persisting a session',
      (tester) async {
    final vault = MemoryVault()..consent = true;
    await start(tester, vault, api(success: false));
    await submit(tester);
    expect(find.text('账号或密码错误'), findsOneWidget);
    expect(vault.saved, isNull);
    expect(adCalls.map((c) => c.method), [
      'getCachedServices',
      'prepareServices',
      'updateUserInfo',
      'initialize'
    ]);
  });

  testWidgets('secure persistence failure cannot enter the app',
      (tester) async {
    final vault = MemoryVault()
      ..consent = true
      ..rejectWrites = true;
    await start(tester, vault, api());
    await submit(tester);
    expect(find.text('无法保存登录状态，请重试'), findsOneWidget);
    expect(find.text('Tange 广告 SDK'), findsNothing);
    expect(adCalls.map((c) => c.method), [
      'getCachedServices',
      'prepareServices',
      'updateUserInfo',
      'initialize'
    ]);
  });

  testWidgets(
      'changed configuration reloads iOS automatically and clears old identity',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final vault = MemoryVault()
      ..consent = true
      ..saved = savedLogin();
    await start(tester, vault, api());
    expect(find.text('设备列表'), findsOneWidget);
    expect(find.text('用户协议与隐私政策'), findsNothing);
    expect(adCalls.any((c) => c.method == 'showLaunch'), isTrue);
    expect(
        adCalls
            .singleWhere((c) => c.method == 'showLaunch')
            .arguments['backgroundAsset'],
        AppLaunchBranding.backgroundAsset);
    final options =
        adCalls.singleWhere((c) => c.method == 'initialize').arguments as Map;
    expect(options['userId'], 42);
    expect(options['token'], 'cached-token');
    expect(vault.saved?.session.token, 'cached-token');
    expect(vault.saved?.credentials?.password, ' saved-only-password ');
    expect(adCalls.first.method, 'getCachedServices');
    await tester.tap(find.text('广告演示'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('应用配置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('正式环境'));
    await tester.pump();
    await tester.ensureVisible(find.text('保存配置'));
    await tester.tap(find.text('保存配置'));
    await tester.pumpAndSettle();
    expect(vault.saved, isNull);
    expect(find.text('请重新启动应用'), findsNothing);
    expect(find.text('欢迎登录'), findsOneWidget);
    expect(find.text('正式环境'), findsOneWidget);
    expect(find.text('设备列表'), findsNothing);
    expect(adCalls.where((c) => c.method == 'initialize'), hasLength(2));
    final reset =
        adCalls.indexWhere((c) => c.method == 'resetForConfigurationChange');
    final nextInit = adCalls.lastIndexWhere((c) => c.method == 'initialize');
    expect(reset,
        greaterThan(adCalls.indexWhere((c) => c.method == 'disableHotStart')));
    expect(nextInit, greaterThan(reset));
    expect(adCalls[nextInit].arguments['environment'], 'production');
    expect(adCalls[nextInit].arguments['token'], isNull);
    expect(adCalls[nextInit].arguments['userId'], 0);
    final identity = adCalls.lastWhere((c) => c.method == 'updateUserInfo');
    expect(identity.arguments['userId'], 0);
    expect(identity.arguments['token'], '');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('设备列表'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  Future<void> changeFromLogin(WidgetTester tester) async {
    await tester.tap(find.text('测试环境'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('正式环境'));
    await tester.pump();
    await tester.ensureVisible(find.text('保存配置'));
    await tester.tap(find.text('保存配置'));
    await tester.pumpAndSettle();
  }

  testWidgets('unchanged normalized app settings do not restart or refresh ads',
      (tester) async {
    final vault = MemoryVault()..consent = true;
    await start(tester, vault, api());
    final before = adCalls.length;
    await tester.tap(find.text('测试环境'));
    await tester.pumpAndSettle();
    expect(find.byType(AdConfigCacheSection), findsNothing);
    await tester.enterText(find.byType(TextField).first, ' YOUR_TEST_APP_ID ');
    await tester.ensureVisible(find.text('保存配置'));
    await tester.tap(find.text('保存配置'));
    await tester.pumpAndSettle();
    expect(find.text('欢迎登录'), findsOneWidget);
    expect(find.text('请重新启动应用'), findsNothing);
    expect(adCalls.length, before);
  });

  testWidgets('invalid configuration stays on editor without restart',
      (tester) async {
    final vault = MemoryVault()..consent = true;
    await start(tester, vault, api());
    final before = adCalls.length;
    await tester.tap(find.text('测试环境'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, ' ');
    await tester.ensureVisible(find.text('保存配置'));
    await tester.tap(find.text('保存配置'));
    await tester.pumpAndSettle();
    expect(find.byType(DemoAppConfigurationPage), findsOneWidget);
    expect(find.text('App ID 和包名不能为空'), findsOneWidget);
    expect(adCalls.length, before);
    expect(await DemoAppConfigurationStore.load(), configuration);
  });

  testWidgets(
      'Android restart is requested only after cleanup and can retry failure',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final vault = MemoryVault()..consent = true;
    await start(tester, vault, api());
    vault.rejectClear = true;
    var restarts = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('com.tange365.icam365/demo_navigation'),
            (call) async {
      expect(call.method, 'restartApp');
      expect(vault.saved, isNull);
      expect(
          adCalls
              .lastWhere((c) => c.method == 'updateUserInfo')
              .arguments['token'],
          '');
      expect(await DemoAppConfigurationStore.load(),
          DemoAppConfiguration.preset(DemoApiEnvironment.production));
      restarts++;
      return null;
    });
    await changeFromLogin(tester);
    expect(restarts, 0);
    expect(find.text('配置已保存，但重启准备未完成，请重试。'), findsOneWidget);
    expect(find.text('欢迎登录'), findsNothing);
    vault.rejectClear = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(restarts, 1);
    expect(adCalls.where((c) => c.method == 'initialize'), hasLength(1));
    expect(find.text('欢迎登录'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets(
      'iOS App ID edit reloads automatically without switching environment',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final vault = MemoryVault()..consent = true;
    await start(tester, vault, api());
    await tester.tap(find.text('测试环境'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'custom-id');
    await tester.ensureVisible(find.text('保存配置'));
    await tester.tap(find.text('保存配置'));
    await tester.pumpAndSettle();
    expect(find.text('请重新启动应用'), findsNothing);
    expect(find.text('欢迎登录'), findsOneWidget);
    expect((await DemoAppConfigurationStore.load()).appId, 'custom-id');
    expect(adCalls.where((c) => c.method == 'initialize'), hasLength(2));
    expect(
        adCalls.lastWhere((c) => c.method == 'initialize').arguments['appId'],
        'custom-id');
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets(
      'iOS reset failure keeps admission blocked and retries before reload',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final vault = MemoryVault()..consent = true;
    await start(tester, vault, api());
    var failReset = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, (call) async {
      adCalls.add(call);
      if (call.method == 'resetForConfigurationChange' && failReset) {
        throw PlatformException(code: 'reset_failed');
      }
      if (call.method == 'getCachedServices' ||
          call.method == 'prepareServices') {
        return {
          'open_api': 'https://discovered.prod',
          'api': 'https://business.prod',
          'source': 'ep'
        };
      }
      return null;
    });
    await changeFromLogin(tester);
    expect(find.text('欢迎登录'), findsNothing);
    expect(find.text('重试'), findsOneWidget);
    expect(adCalls.where((c) => c.method == 'initialize'), hasLength(1));
    failReset = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('欢迎登录'), findsOneWidget);
    expect(find.text('正式环境'), findsOneWidget);
    expect(adCalls.where((c) => c.method == 'initialize'), hasLength(2));
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a session saved for another environment cannot be restored',
      (tester) async {
    final vault = MemoryVault()
      ..consent = true
      ..saved = savedLogin(
          config: DemoAppConfiguration.preset(DemoApiEnvironment.production));
    await start(tester, vault, api());
    expect(vault.saved, isNull);
    expect(find.text('欢迎登录'), findsOneWidget);
    expect(adCalls.map((c) => c.method), [
      'getCachedServices',
      'prepareServices',
      'updateUserInfo',
      'initialize'
    ]);
    expect(adCalls.last.arguments['userId'], 0);
  });

  testWidgets('cached identity needs neither password login nor a vault write',
      (tester) async {
    final login = savedLogin();
    final vault = MemoryVault()
      ..consent = true
      ..rejectWrites = true
      ..saved = SavedHostLogin(session: login.session, credentials: null);
    var requests = 0;
    await start(
        tester, vault, api(success: false, onRequest: () => requests++));
    expect(requests, 0);
    expect(find.text('设备列表'), findsOneWidget);
    final options =
        adCalls.singleWhere((c) => c.method == 'initialize').arguments as Map;
    expect(options['token'], 'cached-token');
    expect(options['userId'], 42);
    expect(adCalls.take(4).map((c) => c.method), [
      'getCachedServices',
      'prepareServices',
      'updateUserInfo',
      'initialize'
    ]);
    expect(jsonEncode(adCalls.map((c) => c.arguments).toList()),
        isNot(contains('saved-only-password')));
  });

  testWidgets('cached identity and initialization do not wait for EP refresh',
      (tester) async {
    final vault = MemoryVault()
      ..consent = true
      ..saved = savedLogin();
    final discovery = Completer<Map<String, Object>>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, (call) async {
      adCalls.add(call);
      if (call.method == 'getCachedServices') {
        return {
          'open_api': 'https://cached.test',
          'api': 'https://business.test',
          'source': 'cache'
        };
      }
      if (call.method == 'prepareServices') return discovery.future;
      if (call.method == 'capabilities') return {'embeddedSplash': false};
      if (call.method == 'showLaunch') return {'reason': 'closed'};
      return null;
    });
    await tester.pumpWidget(DemoHostApp(
        api: api(), store: vault, minimumLaunchDuration: Duration.zero));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(adCalls.take(4).map((c) => c.method), [
      'getCachedServices',
      'prepareServices',
      'updateUserInfo',
      'initialize'
    ]);
    discovery.complete({
      'open_api': 'https://fallback.test',
      'api': 'https://business.test',
      'source': 'cache',
      'fallbackReason': 'timeout'
    });
    await tester.pumpAndSettle();
    expect(adCalls.where((c) => c.method == 'initialize'), hasLength(1));
    expect(find.text('设备列表'), findsOneWidget);
  });

  testWidgets(
      'explicit SDK auth failure clears cached identity without retry loop',
      (tester) async {
    final vault = MemoryVault()
      ..consent = true
      ..saved = savedLogin();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, (call) async {
      adCalls.add(call);
      if (call.method == 'prepareServices' ||
          call.method == 'getCachedServices') {
        return {
          'open_api': 'https://open.test',
          'api': 'https://business.test',
          'source': 'default'
        };
      }
      if (call.method == 'initialize') {
        throw PlatformException(code: 'authentication_failed');
      }
      return null;
    });
    await start(tester, vault, api());
    expect(vault.saved, isNull);
    expect(find.text('登录已失效，请重新登录'), findsOneWidget);
    expect(find.text('欢迎登录'), findsOneWidget);
    expect(adCalls.where((c) => c.method == 'initialize'), hasLength(1));
  });

  testWidgets(
      'network init failure keeps identity and does not initialize twice',
      (tester) async {
    final vault = MemoryVault()
      ..consent = true
      ..saved = savedLogin();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TangeAds.channel, (call) async {
      adCalls.add(call);
      if (call.method == 'prepareServices' ||
          call.method == 'getCachedServices') {
        return {
          'open_api': 'https://open.test',
          'api': 'https://business.test',
          'source': 'default'
        };
      }
      if (call.method == 'initialize') {
        throw PlatformException(code: 'initialization_failed');
      }
      return null;
    });
    await start(tester, vault, api());
    expect(vault.saved, isNotNull);
    expect(find.text('设备列表'), findsOneWidget);
    expect(adCalls.where((c) => c.method == 'initialize'), hasLength(1));
  });

  testWidgets('vault access retry restores cached identity without login',
      (tester) async {
    final vault = MemoryVault()
      ..consent = true
      ..saved = savedLogin()
      ..rejectReads = true;
    var requests = 0;
    await start(tester, vault, api(onRequest: () => requests++));
    expect(find.text('启动准备失败，请解锁设备后重试'), findsOneWidget);
    expect(vault.saved, isNotNull);
    expect(requests, 0);
    vault.rejectReads = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(requests, 0);
    expect(find.text('设备列表'), findsOneWidget);
    expect(vault.saved?.session.token, 'cached-token');
  });

  testWidgets('stored consent initializes ads on restart without a login',
      (tester) async {
    final vault = MemoryVault()..consent = true;
    var loginRequests = 0;
    await start(tester, vault, api(onRequest: () => loginRequests++));
    expect(find.text('欢迎登录'), findsOneWidget);
    expect(find.text('用户协议与隐私政策'), findsNothing);
    expect(loginRequests, 0);
    expect(adCalls.map((c) => c.method), [
      'getCachedServices',
      'prepareServices',
      'updateUserInfo',
      'initialize'
    ]);
    expect(adCalls.singleWhere((c) => c.method == 'updateUserInfo').arguments,
        {'userId': 0, 'token': ''});
    expect(adCalls.last.arguments['userId'], 0);
    expect(adCalls.last.arguments, isNot(contains('token')));
  });

  for (final (code, message) in [
    ('authentication_failed', 'auth_failed'),
    ('initialization_failed', 'topon_initialization_failed'),
    ('initialization_not_started', 'ads_disabled'),
    ('initialization_not_started', 'Advertising configuration refresh failed'),
  ]) {
    testWidgets(
        'guest $message allows login then retries with the new identity',
        (tester) async {
      final vault = MemoryVault()..consent = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(TangeAds.channel, (call) async {
        adCalls.add(call);
        if (call.method == 'prepareServices' ||
            call.method == 'getCachedServices') {
          return {
            'open_api': 'https://open.test',
            'api': 'https://business.test',
            'source': 'default'
          };
        }
        if (call.method == 'initialize' && call.arguments['userId'] == 0) {
          throw PlatformException(code: code, message: message);
        }
        if (call.method == 'capabilities') return {'embeddedSplash': false};
        return null;
      });
      await start(tester, vault, api());
      expect(find.text('欢迎登录'), findsOneWidget);
      expect(find.text('登录已失效，请重新登录'), findsNothing);
      expect(adCalls.where((c) => c.method == 'initialize'), hasLength(1));
      expect(adCalls.where((c) => c.method == 'enableHotStart'), isEmpty);
      await submit(tester);
      expect(find.text('设备列表'), findsOneWidget);
      expect(vault.saved?.session.token, 'test-only-token');
      final init = adCalls.where((c) => c.method == 'initialize').toList();
      expect(init, hasLength(2));
      expect(init.last.arguments['userId'], 42);
      expect(init.last.arguments['token'], 'test-only-token');
      expect(adCalls.where((c) => c.method == 'enableHotStart'), hasLength(1));
      expect(adCalls.where((c) => c.method == 'showLaunch'), isEmpty);
    });
  }
  testWidgets(
      'restored token cannot admit devices or SDK identity until authenticated',
      (tester) async {
    final reply = Completer<http.Response>();
    final vault = MemoryVault()
      ..consent = true
      ..saved = savedLogin();
    final requests = <http.Request>[];
    final auth = IcamAuthApi(client: MockClient((r) {
      requests.add(r);
      return reply.future;
    }));
    await tester.pumpWidget(DemoHostApp(
        api: auth, store: vault, minimumLaunchDuration: Duration.zero));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(HostLaunchPage), findsOneWidget);
    expect(find.text('设备列表'), findsNothing);
    expect(
        adCalls.any(
            (c) => c.method == 'initialize' || c.method == 'updateUserInfo'),
        isFalse);
    expect(requests.single.url.path, '/v2/auth/token');
    expect(requests.single.method, 'GET');
    reply.complete(
        http.Response('{"ok":1,"code":200,"data":{"user_id":42}}', 200));
    await tester.pumpAndSettle();
    expect(find.text('设备列表'), findsOneWidget);
    expect(vault.saved?.session.token, 'cached-token');
  });

  testWidgets(
      'startup 401 clears vault and SDK and a second launch stays on login',
      (tester) async {
    final vault = MemoryVault()
      ..consent = true
      ..saved = savedLogin();
    var requests = 0;
    final auth = IcamAuthApi(client: MockClient((_) async {
      requests++;
      return http.Response('', 401);
    }));
    await start(tester, vault, auth);
    expect(find.text('欢迎登录'), findsOneWidget);
    expect(find.text('登录已失效，请重新登录'), findsOneWidget);
    expect(find.text('设备列表'), findsNothing);
    expect(vault.saved, isNull);
    expect(
        adCalls
            .where((c) => c.method == 'updateUserInfo')
            .last
            .arguments['token'],
        '');
    expect(
        adCalls
            .where((c) => c.method == 'initialize')
            .every((c) => c.arguments['userId'] == 0),
        isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await start(tester, vault, auth);
    expect(find.text('欢迎登录'), findsOneWidget);
    expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('login-account')))
            .controller!
            .text,
        'saved@example.com');
    expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('login-password')))
            .controller!
            .text,
        isEmpty);
    expect((await LoginAccountStore.read(configuration))!.areaCode, '44');
    expect(requests, 1);
  });

  testWidgets(
      'startup validation timeout opens login and ignores a late success',
      (tester) async {
    final vault = MemoryVault()
      ..consent = true
      ..saved = savedLogin();
    final reply = Completer<http.Response>();
    final auth = IcamAuthApi(client: MockClient((_) => reply.future));
    await tester.pumpWidget(DemoHostApp(
        api: auth, store: vault, minimumLaunchDuration: Duration.zero));
    await tester.pump();
    await tester.pump(const Duration(seconds: 14));
    expect(find.byType(HostLaunchPage), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(HostLoginPage), findsOneWidget);
    expect(find.text('登录校验超时，请检查网络后重试'), findsOneWidget);
    expect(
        adCalls.where(
            (c) => c.method == 'showLaunch' || c.method == 'startLaunch'),
        isEmpty);
    expect(find.byType(HostLaunchPage), findsNothing);
    expect(find.text('saved@example.com'), findsOneWidget);
    expect(vault.saved?.session.token, 'cached-token');
    final identity = adCalls.singleWhere((c) => c.method == 'updateUserInfo');
    expect(identity.arguments['userId'], 0);
    expect(identity.arguments['token'], '');

    reply.complete(
        http.Response('{"ok":1,"code":200,"data":{"user_id":42}}', 200));
    await tester.pumpAndSettle();
    expect(find.byType(HostLoginPage), findsOneWidget);
    expect(find.text('设备列表'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await start(tester, vault, api());
    expect(find.text('设备列表'), findsOneWidget);
  });

  for (final failure in ['offline', 'http_error', 'invalid_response']) {
    testWidgets('startup $failure opens login and retains the saved session',
        (tester) async {
      final vault = MemoryVault()
        ..consent = true
        ..saved = savedLogin();
      final auth = IcamAuthApi(client: MockClient((_) async {
        if (failure == 'offline') throw http.ClientException('offline');
        if (failure == 'http_error') return http.Response('', 503);
        return http.Response('invalid json', 200);
      }));
      await start(tester, vault, auth);
      expect(find.byType(HostLoginPage), findsOneWidget);
      expect(find.byType(HostLaunchPage), findsNothing);
      expect(find.text('设备列表'), findsNothing);
      expect(find.byKey(const Key('login-account')), findsOneWidget);
      expect(vault.saved?.session.token, 'cached-token');
      final guest = adCalls.singleWhere((c) => c.method == 'updateUserInfo');
      expect(guest.arguments['userId'], 0);
      expect(guest.arguments['token'], '');
      expect(
          adCalls.where(
              (c) => c.method == 'showLaunch' || c.method == 'startLaunch'),
          isEmpty);

      await tester.pumpWidget(const SizedBox());
      await start(tester, vault, api());
      expect(find.text('设备列表'), findsOneWidget);
    });
  }

  for (final optional in [false, true]) {
    testWidgets(
        'runtime ${optional ? "optional" : "list"} 401 leaves no session or home',
        (tester) async {
      final vault = MemoryVault()
        ..consent = true
        ..saved = savedLogin();
      final device = DemoDeviceApi(client: MockClient((r) async {
        if (optional && r.url.path == '/v2/device/list') {
          return http.Response(
              '{"ok":1,"code":200,"data":{"items":[{"device_id":"test-device"}],"total":1}}',
              200);
        }
        return http.Response('', 401);
      }));
      await start(tester, vault, api(), deviceApi: device);
      expect(find.text('欢迎登录'), findsOneWidget);
      expect(find.text('登录已失效，请重新登录'), findsOneWidget);
      expect(find.text('设备列表'), findsNothing);
      expect(vault.saved, isNull);
      expect(
          adCalls
              .where((c) => c.method == 'updateUserInfo')
              .last
              .arguments['token'],
          '');
    });
  }

  testWidgets(
      'cleanup failure blocks admission and retry completes persistent deletion',
      (tester) async {
    final vault = MemoryVault()
      ..consent = true
      ..saved = savedLogin()
      ..rejectClear = true;
    final auth =
        IcamAuthApi(client: MockClient((_) async => http.Response('', 401)));
    await start(tester, vault, auth);
    expect(find.text('登录状态清理未完成，请重试'), findsOneWidget);
    expect(find.text('设备列表'), findsNothing);
    expect(find.text('欢迎登录'), findsNothing);
    // SDK clear was attempted even though persistence failed.
    expect(
        adCalls
            .where((c) => c.method == 'updateUserInfo')
            .last
            .arguments['token'],
        '');
    vault.rejectClear = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(vault.saved, isNull);
    expect(find.text('欢迎登录'), findsOneWidget);
  });

  testWidgets(
      'late expiry from an old session cannot clear a newly logged in session',
      (tester) async {
    final vault = MemoryVault()
      ..consent = true
      ..saved = savedLogin();
    await start(tester, vault, api());
    final oldPage = tester.widget<ColdStartDemo>(find.byType(ColdStartDemo));
    oldPage.onLogout!.call();
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认退出'));
    await tester.pumpAndSettle();
    await submit(tester);
    expect(vault.saved?.session.token, 'test-only-token');
    oldPage.onAuthenticationExpired!.call();
    oldPage.onLogout!.call();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('设备列表'), findsOneWidget);
    expect(vault.saved?.session.token, 'test-only-token');
  });

  for (final dismiss in ['cancel', 'back', 'barrier']) {
    testWidgets('logout $dismiss preserves the session and SDK identity',
        (tester) async {
      final vault = MemoryVault()
        ..consent = true
        ..saved = savedLogin();
      await start(tester, vault, api());
      final saved = vault.saved;
      final identityCalls =
          adCalls.where((c) => c.method == 'updateUserInfo').length;
      final disableCalls =
          adCalls.where((c) => c.method == 'disableHotStart').length;
      await tester.tap(find.byTooltip('退出登录'));
      await tester.pumpAndSettle();
      expect(find.text('确定要退出当前账号吗？退出后需要重新登录。'), findsOneWidget);
      expect(vault.saved, same(saved));
      if (dismiss == 'cancel') {
        await tester.tap(find.text('取消'));
      } else if (dismiss == 'back') {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tapAt(const Offset(10, 10));
      }
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('设备列表'), findsOneWidget);
      expect(vault.saved, same(saved));
      expect(adCalls.where((c) => c.method == 'updateUserInfo'),
          hasLength(identityCalls));
      expect(adCalls.where((c) => c.method == 'disableHotStart'),
          hasLength(disableCalls));
      // Dismissing a prompt must not prevent opening it again.
      await tester.tap(find.byTooltip('退出登录'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
    });
  }

  testWidgets(
      'repeated logout requests show one prompt and clear identity once',
      (tester) async {
    final vault = MemoryVault()
      ..consent = true
      ..saved = savedLogin();
    await start(tester, vault, api());
    final page = tester.widget<ColdStartDemo>(find.byType(ColdStartDemo));
    adCalls.clear();
    page.onLogout!.call();
    page.onLogout!.call();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(vault.saved, isNotNull);
    expect(adCalls.where((c) => c.method == 'updateUserInfo'), isEmpty);
    await tester.tap(find.text('确认退出'));
    await tester.pumpAndSettle();
    expect(find.text('欢迎登录'), findsOneWidget);
    expect(vault.saved, isNull);
    expect(adCalls.where((c) => c.method == 'updateUserInfo'), hasLength(1));
    expect(adCalls.singleWhere((c) => c.method == 'updateUserInfo').arguments,
        {'userId': 0, 'token': ''});
  });

  testWidgets('session expiry closes a pending logout prompt without approval',
      (tester) async {
    final vault = MemoryVault()
      ..consent = true
      ..saved = savedLogin();
    await start(tester, vault, api());
    final page = tester.widget<ColdStartDemo>(find.byType(ColdStartDemo));
    page.onLogout!.call();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    page.onAuthenticationExpired!.call();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('登录已失效，请重新登录'), findsOneWidget);
    expect(find.text('欢迎登录'), findsOneWidget);
    expect(vault.saved, isNull);
    await submit(tester);
    expect(find.text('设备列表'), findsOneWidget);
    page.onLogout!.call();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(vault.saved?.session.token, 'test-only-token');
  });
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads_example/app/login_page.dart';
import 'package:tange_ads_example/app/auth_api.dart';
import 'package:tange_ads_example/app_configuration.dart';

void main() {
  const channel = MethodChannel('com.tange.ads/methods');
  tearDown(() => TestDefaultBinaryMessengerBinding
      .instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));
  testWidgets('scan commits verified identity without password',
      (tester) async {
    HostSession? saved;
    var called = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'scanDebuggingCode') return 'opaque-code';
      if (call.method == 'authenticateDebuggingCode') {
        return {
          'userId': 42,
          'token': 'validated',
          'appId': 'YOUR_TEST_APP_ID',
          'packageName': 'com.tange365.icam365'
        };
      }
      throw StateError('Unexpected call');
    });
    await tester.pumpWidget(MaterialApp(
        home: HostLoginPage(
      configuration: DemoAppConfiguration.preset(DemoApiEnvironment.test),
      api: IcamAuthApi(),
      privacyAccepted: true,
      onConsent: () {},
      onConfigure: () {},
      onAuthenticated: (session, credentials) async {
        called = true;
        saved = session;
        expect(credentials, isNull);
      },
    )));
    await tester.ensureVisible(find.byKey(const Key('login-scan-code')));
    await tester.tap(find.byKey(const Key('login-scan-code')));
    await tester.pumpAndSettle();
    expect(called, isTrue);
    expect(saved?.userId, '42');
    expect(saved?.token, 'validated');
  });
  testWidgets('failed authentication never commits session', (tester) async {
    var commits = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'scanDebuggingCode') return 'invalid-code';
      throw PlatformException(
          code: 'authentication_failed', message: '登录令牌已失效');
    });
    await tester.pumpWidget(MaterialApp(
        home: HostLoginPage(
      configuration: DemoAppConfiguration.preset(DemoApiEnvironment.test),
      api: IcamAuthApi(),
      privacyAccepted: true,
      onConsent: () {},
      onConfigure: () {},
      onAuthenticated: (_, __) async {
        commits++;
      },
    )));
    await tester.ensureVisible(find.byKey(const Key('login-scan-code')));
    await tester.tap(find.byKey(const Key('login-scan-code')));
    await tester.pumpAndSettle();
    expect(commits, 0);
    expect(find.text('登录令牌已失效'), findsOneWidget);
  });
}

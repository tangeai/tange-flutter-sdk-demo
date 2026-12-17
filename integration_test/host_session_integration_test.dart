import 'package:tange_ads_example/platform/demo_host_channels.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:tange_ads_example/app/auth_api.dart';
import 'package:tange_ads_example/app/session_store.dart';
import 'package:tange_ads_example/app/login_credentials.dart';
import 'package:tange_ads_example/app_configuration.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('app native vault writes, restores and deletes a session',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(child: Text('Session storage verification'))),
    ));
    await tester.pumpAndSettle();
    final previous =
        await DemoHostChannels.session.invokeMethod<String>('read');
    final store = HostSessionStore();
    try {
      await store.save(
          HostSession(
              userId: '42',
              token: 'integration-only-not-a-real-token',
              nickname: 'Storage test',
              configuration:
                  DemoAppConfiguration.preset(DemoApiEnvironment.test)),
          credentials: const HostLoginCredentials(
              username: 'test@example.com',
              password: 'integration-only-password',
              areaCode: '86'));
      final restored = await store.read();
      expect(restored?.session.userId, '42');
      expect(restored?.session.token, 'integration-only-not-a-real-token');
      expect(restored?.credentials?.username, 'test@example.com');
      expect(restored?.credentials?.password, 'integration-only-password');
      await store.clear();
      expect(await store.read(), isNull);
    } finally {
      if (previous != null) {
        await DemoHostChannels.session.invokeMethod<void>('write', previous);
      } else {
        await store.clear();
      }
    }
  });
}

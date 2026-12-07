import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:tange_ads_example/app/session_store.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('read-only device API session compatibility probe',
      (tester) async {
    final saved = await HostSessionStore().read();
    expect(saved, isNotNull, reason: 'Requires an already signed-in Demo');
    final session = saved!.session;
    final client = http.Client();
    try {
      for (final variant in ['base', 'user_id', 'sdk_headers']) {
        final response = await client
            .post(
                Uri.parse(
                    '${session.configuration.openApiHost}/v2/device/list'),
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': session.token,
                  'X-Tg-App-Id': session.configuration.appId,
                  'X-Tg-App-Pkgname': session.configuration.packageName,
                  'X-Tg-App-Platform': 'android',
                  'X-Tg-Platform': 'android',
                  if (variant == 'sdk_headers') 'X-Tg-App-Sdk-Version': '1.0.0',
                  if (variant == 'sdk_headers') 'X-Tg-Sdk-Version': '1.0.0',
                },
                body: jsonEncode({
                  'uuid': '',
                  'device_id': '',
                  'name': '',
                  'offset': 0,
                  'limit': 1,
                  if (variant == 'user_id') 'user_id': int.parse(session.userId)
                }))
            .timeout(const Duration(seconds: 15));
        final envelope = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
        final data = envelope['data'];
        // No identity, credentials, names, IDs, URLs or raw bodies are printed.
        final message = envelope['msg']?.toString() ?? '';
        final categories = [
          'user_id',
          '用户',
          '参数',
          'TIVS',
          'token',
          'Token',
          '登录',
          '版本',
          '身份',
          'App',
          'APP'
        ].where((s) => message.contains(s)).join(',');
        // ignore: avoid_print
        print(
            'DEVICE_PROBE variant=$variant http=${response.statusCode} code=${envelope['code']} ok=${envelope['ok']} message_categories=$categories message=${message.replaceAll(session.token, '[redacted]').replaceAll(RegExp(r'[0-9]{5,}'), '[number]').replaceAll(RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+'), '[email]')} items=${data is Map && data['items'] is List ? (data['items'] as List).length : -1}');
      }
    } finally {
      client.close();
    }
  });
}

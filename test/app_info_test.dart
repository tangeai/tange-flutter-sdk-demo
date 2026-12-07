import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads_example/app/app_info.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.tange365.icam365/demo_app_info');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('app version and build come from the host system bridge', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'getAppInfo');
      return {'version': '7.8.9', 'buildNumber': '4321'};
    });
    final info = await DemoAppInfo.load();
    expect(info.headers, {'X-Tg-App-Version': '7.8.9'});
    expect(info.buildNumber, '4321');
  });

  test('invalid system metadata is rejected without a fabricated version',
      () async {
    for (final metadata in [
      <String, Object>{},
      {'version': '1.0.0\r\nBad: header', 'buildNumber': '1'},
      {'version': '1.0.0', 'buildNumber': 'invalid'},
    ]) {
      messenger.setMockMethodCallHandler(channel, (_) async => metadata);
      await expectLater(DemoAppInfo.load(), throwsFormatException);
    }
  });
}

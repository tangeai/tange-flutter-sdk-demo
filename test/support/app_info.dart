import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void mockInstalledAppInfo() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('com.tange365.icam365/demo_app_info'),
    (call) async => {'version': '7.8.9', 'buildNumber': '4321'},
  );
}

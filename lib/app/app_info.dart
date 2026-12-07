import 'package:flutter/services.dart';

/// Host package metadata, read from PackageManager / Bundle.main.
class DemoAppInfo {
  const DemoAppInfo(this.version, this.buildNumber);
  final String version;
  final String buildNumber;
  static const _channel = MethodChannel('com.tange365.icam365/demo_app_info');

  static Future<DemoAppInfo> load() async {
    final data = await _channel
        .invokeMapMethod<String, Object?>('getAppInfo')
        .timeout(const Duration(seconds: 3));
    final version = data?['version'];
    final build = data?['buildNumber'];
    if (version is! String ||
        version.trim().isEmpty ||
        version.contains(RegExp(r'[\r\n]')) ||
        build is! String ||
        !RegExp(r'^[0-9]+(?:\.[0-9]+)*$').hasMatch(build)) {
      throw const FormatException('Invalid installed app version');
    }
    return DemoAppInfo(version, build);
  }

  Map<String, String> get headers => {'X-Tg-App-Version': version};
}

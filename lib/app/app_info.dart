import '../platform/demo_host_channels.dart';

/// Host package metadata, read from PackageManager / Bundle.main.
class DemoAppInfo {
  const DemoAppInfo(this.version, this.buildNumber);
  final String version;
  final String buildNumber;

  static Future<DemoAppInfo> load() async {
    final data =
        await DemoHostChannels.appInfo().timeout(const Duration(seconds: 3));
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

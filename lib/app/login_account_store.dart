import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../app_configuration.dart';

/// A form hint, independent of the secure session. Never contains a password or token.
class RememberedLoginAccount {
  const RememberedLoginAccount(
      {required this.username, required this.areaCode});

  final String username;
  final String areaCode;
}

class LoginAccountStore {
  static String _key(DemoAppConfiguration configuration) =>
      'tange_demo_last_account_v1:${jsonEncode([
            configuration.environment.name,
            configuration.appId.trim(),
            configuration.packageName.trim(),
          ])}';

  static Future<RememberedLoginAccount?> read(
      DemoAppConfiguration configuration) async {
    final raw =
        (await SharedPreferences.getInstance()).get(_key(configuration));
    if (raw is! String) return null;
    try {
      final value = jsonDecode(raw);
      if (value is! Map<String, dynamic>) return null;
      final username = value['username'];
      final areaCode = value['areaCode'];
      if (username is! String ||
          username.trim().isEmpty ||
          areaCode is! String ||
          !RegExp(r'^\d{1,4}$').hasMatch(areaCode)) {
        return null;
      }
      return RememberedLoginAccount(
          username: username.trim(), areaCode: areaCode);
    } on FormatException {
      return null;
    }
  }

  static Future<void> save(DemoAppConfiguration configuration,
      RememberedLoginAccount account) async {
    final saved = await (await SharedPreferences.getInstance()).setString(
      _key(configuration),
      jsonEncode(
          {'username': account.username.trim(), 'areaCode': account.areaCode}),
    );
    if (!saved) throw StateError('Unable to remember login account');
  }
}

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_api.dart';
import 'login_credentials.dart';

/// One atomic vault entry binds credentials to the successful login's config.
class SavedHostLogin {
  const SavedHostLogin({required this.session, required this.credentials});
  final HostSession session;
  final HostLoginCredentials? credentials;
}

class HostSessionStore {
  static const channel = MethodChannel('com.tange365.icam365/demo_session');
  static const consentKey = 'tange_demo_privacy_consent_v1';

  Future<bool> hasConsent() async =>
      (await SharedPreferences.getInstance()).getBool(consentKey) ?? false;

  Future<void> acceptConsent() async {
    if (!await (await SharedPreferences.getInstance())
        .setBool(consentKey, true)) {
      throw const HostAuthException('协议确认未能保存，请重试');
    }
  }

  Future<SavedHostLogin?> read() async {
    final value = await channel.invokeMethod<String>('read');
    if (value == null) return null;
    try {
      final json = jsonDecode(value);
      if (json is Map<String, dynamic> && json['version'] == 2) {
        final sessionJson = json['session'];
        final credentialsJson = json['credentials'];
        final session = sessionJson is Map<String, dynamic>
            ? HostSession.fromJson(sessionJson)
            : null;
        final credentials = credentialsJson is Map<String, dynamic>
            ? HostLoginCredentials.fromJson(credentialsJson)
            : null;
        if (session != null) {
          return SavedHostLogin(session: session, credentials: credentials);
        }
      }
    } on FormatException {
      // Corrupt entries require manual login. Valid v2 identities do not need a password.
    }
    await clear();
    return null;
  }

  Future<void> save(HostSession session, {HostLoginCredentials? credentials}) =>
      channel.invokeMethod<void>(
          'write',
          jsonEncode({
            'version': 2,
            'session': session.toJson(),
            'credentials': credentials?.toJson(),
          }));

  Future<void> clear() => channel.invokeMethod<void>('delete');
}

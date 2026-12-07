import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:tange_ads/tange_ads.dart';

import 'auth_api.dart';

/// The host owns the authenticated session. Native code owns permission and
/// registration. Either can become ready first, including after a token refresh.
class DemoPush with WidgetsBindingObserver {
  DemoPush(this.api) {
    WidgetsBinding.instance.addObserver(this);
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'registrationChanged') refresh();
    });
  }

  static const _channel = MethodChannel('com.tange365.icam365/demo_push');
  final IcamAuthApi api;
  HostSession? _session;
  (String, String, bool?)? _bound;
  bool _running = false;
  bool _requested = false;
  bool _disposed = false;
  Timer? _retry;

  void setSession(HostSession? session) {
    _retry?.cancel();
    _session = session;
    _bound = null;
    refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  void refresh() {
    if (_session == null || _disposed) return;
    _requested = true;
    if (!_running) unawaited(_drain());
  }

  Future<void> _drain() async {
    _running = true;
    try {
      while (_requested && !_disposed) {
        _requested = false;
        final session = _session;
        if (session == null) break;
        try {
          final data = await _channel
              .invokeMapMethod<String, dynamic>('register')
              .timeout(const Duration(seconds: 30));
          if (!identical(session, _session) || data == null) continue;
          final id = data['id'];
          final channel = data['channel'];
          final isTest = data['isTest'] as bool?;
          if (id is! String ||
              id.isEmpty ||
              (channel != 'aliyun' && channel != 'apple')) {
            continue;
          }
          final key = (channel as String, id, isTest);
          if (_bound == key) continue;
          await api.bindPush(session, channel, id, isTest: isTest);
          if (identical(session, _session)) {
            _bound = key;
            _retry?.cancel();
            unawaited(TangeLog.write('binding_ok channel=$channel',
                source: 'FlutterDemo/Push'));
          }
        } on MissingPluginException {
          // A widget test or unsupported host has no native delivery service.
        } catch (error) {
          if (!identical(session, _session)) continue;
          if (error is PlatformException && error.code == 'not_configured') {
            continue;
          }
          unawaited(TangeLog.write('registration_or_binding_failed',
              source: 'FlutterDemo/Push'));
          _retry?.cancel();
          if (!_disposed && identical(session, _session)) {
            _retry = Timer(const Duration(minutes: 1), refresh);
          }
        }
      }
    } finally {
      _running = false;
    }
  }

  void dispose() {
    _disposed = true;
    _session = null;
    _retry?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _channel.setMethodCallHandler(null);
  }
}

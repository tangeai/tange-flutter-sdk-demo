import 'package:flutter/services.dart';
import 'package:tange_ads/tange_ads.dart';

import '../app_configuration.dart';

/// Shared by the consent gate and ad pages for the lifetime of the host App.
/// The host must obtain consent before calling this coordinator.
class DemoAdInitialization {
  DemoAppConfiguration? _readyConfiguration;
  Future<void>? _pending;
  Future<void>? _lastAttempt;
  (DemoAppConfiguration, int, String)? _lastIdentity;

  Future<void> initialize(DemoAppConfiguration configuration,
      {int userId = 0, String token = '', bool retry = false}) async {
    final pending = _pending;
    if (pending != null) {
      try {
        await pending;
      } on Object {
        // A new login identity or explicit retry may proceed after guest failure.
        // Consumers of the same attempt still receive _lastAttempt's error below.
      }
    }
    if (_readyConfiguration != null) {
      if (_readyConfiguration != configuration) {
        throw PlatformException(
            code: 'ad_configuration_changed',
            message: '应用配置已更改，请重启 App 使广告配置生效');
      }
      // Login/logout updates identity through updateUserInfo. A ready vendor
      // runtime must not be initialized again with different user parameters.
      return;
    }
    final identity = (configuration, userId, token);
    // Automatic UI consumers must observe the startup result, not immediately
    // repeat a failed request when it completed before the first frame.
    if (!retry && _lastIdentity == identity && _lastAttempt != null) {
      await _lastAttempt;
      return;
    }
    final operation = TangeAds.initialize(TangeSdkOptions(
      appId: configuration.appId,
      packageName: configuration.packageName,
      environment: configuration.serviceEnvironment,
      testMode: configuration.environment == DemoApiEnvironment.test,
      userId: userId,
      token: token,
    ));
    _pending = operation;
    _lastAttempt = operation;
    _lastIdentity = identity;
    try {
      await operation;
      _readyConfiguration = configuration;
    } finally {
      _pending = null;
    }
  }

  /// Serialize identity changes behind startup so a late native install cannot
  /// restore a guest/previous account over the current login or logout.
  Future<void> updateIdentity(
      {required int userId, required String token}) async {
    try {
      await _pending;
    } on Object {
      // A failed guest initialization must still allow a successful login.
    }
    await TangeAds.updateUserInfo(userId: userId, token: token);
  }
}

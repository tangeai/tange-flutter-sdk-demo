import 'package:flutter/services.dart';

/// Host-only capabilities. Advertising and ad events go through the SDK.
abstract final class DemoHostChannels {
  static const _prefix = 'com.tange365.icam365/demo_';
  static const navigation = MethodChannel('${_prefix}navigation');
  static const session = MethodChannel('${_prefix}session');
  static const localAds = MethodChannel('${_prefix}local_ads');
  static const _push = MethodChannel('${_prefix}push');
  static const _appInfo = MethodChannel('${_prefix}app_info');

  static Future<void> restartApp() =>
      navigation.invokeMethod<void>('restartApp');
  static Future<void> moveToBackground() async {
    if (await navigation.invokeMethod<bool>('moveToBackground') != true) {
      throw PlatformException(
          code: 'background_failed', message: '未能切到后台，请按 Home 或上滑回到桌面');
    }
  }

  static Future<String?> readSession() => session.invokeMethod<String>('read');
  static Future<void> writeSession(String value) =>
      session.invokeMethod<void>('write', value);
  static Future<void> clearSession() => session.invokeMethod<void>('delete');

  static Future<bool?> localAdsEnabled() =>
      localAds.invokeMethod<bool>('isEnabled');
  static Future<String?> mixedSplashPlacementId() =>
      localAds.invokeMethod<String>('mixedSplashPlacementId');

  static Future<Map<String, Object?>?> appInfo() =>
      _appInfo.invokeMapMethod<String, Object?>('getAppInfo');
  static Future<Map<String, dynamic>?> registerPush() =>
      _push.invokeMapMethod<String, dynamic>('register');
  static void listenForPushChanges(void Function()? callback) {
    _push.setMethodCallHandler(callback == null
        ? null
        : (call) async {
            if (call.method == 'registrationChanged') callback();
          });
  }
}

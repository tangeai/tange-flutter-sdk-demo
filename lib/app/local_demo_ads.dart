import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Demo-only placement choices; automatic startup keeps the SDK defaults.
abstract final class LocalDemoAds {
  // All three manual iOS presentations share a dedicated business placement.
  static String _splashPlacement(String androidPlacement) =>
      defaultTargetPlatform == TargetPlatform.iOS
          ? 'YOUR_IOS_SPLASH_ID'
          : androidPlacement;

  static String get customPlacement => _splashPlacement('YOUR_ANDROID_CUSTOM_SPLASH_ID');
  static String get flutterPlacement => _splashPlacement('YOUR_ANDROID_FLUTTER_SPLASH_ID');
  static String get nativePlacement => _splashPlacement('YOUR_ANDROID_NATIVE_SPLASH_ID');
  static String get fallbackPlacement => _splashPlacement('YOUR_ANDROID_FALLBACK_SPLASH_ID');
  static const channel = MethodChannel('com.tange365.icam365/demo_local_ads');

  static String resolvePlacement(String input) {
    final id = input.trim();
    return id.isEmpty ? fallbackPlacement : id;
  }

  /// Reads the native diagnostic switch without fetching or applying config.
  static Future<bool> isEnabled() async {
    try {
      return await channel.invokeMethod<bool>('isEnabled') == true;
    } on Object {
      return false;
    }
  }

  /// Returns the mixed-splash Demo placement from the active private config.
  /// The host reads this value without exposing the full customer config to
  /// Flutter or changing the SDK's public API.
  static Future<String> mixedSplashPlacementId() async {
    try {
      return (await channel.invokeMethod<String>('mixedSplashPlacementId'))
              ?.trim() ??
          '';
    } on Object {
      return '';
    }
  }
}

import 'package:flutter/material.dart';
import 'package:tange_ads/tange_ads.dart';

/// Branding belongs to the host app. Only asset names cross the SDK bridge.
abstract final class AppLaunchBranding {
  static const backgroundAsset =
      'assets/branding/icam365_launch_background.png';
  static const logoAsset = 'assets/branding/icam365_logo.png';
  static const title = 'iCam365';
  static const backgroundColor = Color(0xFFF4FAFF);
}

Future<TangeLaunchResult> showBrandedFullscreen(TangeLaunchOptions options,
    {String? sessionId}) {
  return TangeAds.showLaunch(options,
      sessionId: sessionId,
      brandTitle: AppLaunchBranding.title,
      logoAsset: AppLaunchBranding.logoAsset,
      backgroundAsset: AppLaunchBranding.backgroundAsset,
      // Flutter 3.27 has no Color.toARGB32 yet.
      // ignore: deprecated_member_use
      backgroundColor: AppLaunchBranding.backgroundColor.value);
}

Future<TangeLaunchResult?> showBrandedLaunchPage(
    BuildContext context, TangeLaunchOptions options) {
  return Navigator.of(context).push<TangeLaunchResult>(PageRouteBuilder(
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (pageContext, _, __) => TangeLaunchPage(
      options: options,
      brandTitle: AppLaunchBranding.title,
      logoAsset: AppLaunchBranding.logoAsset,
      backgroundAsset: AppLaunchBranding.backgroundAsset,
      backgroundColor: AppLaunchBranding.backgroundColor,
      onFinished: (result) {
        if (pageContext.mounted &&
            ModalRoute.of(pageContext)?.isCurrent == true) {
          Navigator.of(pageContext).pop(result);
        }
      },
    ),
  ));
}

class AppLaunchBackground extends StatelessWidget {
  const AppLaunchBackground({super.key, this.child});
  final Widget? child;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppLaunchBranding.backgroundColor,
        child: Stack(fit: StackFit.expand, children: [
          Image.asset(AppLaunchBranding.backgroundAsset,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => const SizedBox.expand()),
          if (child != null) child!,
        ]),
      );
}

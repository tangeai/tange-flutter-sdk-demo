import 'package:flutter/material.dart';
import 'package:tange_ads/tange_ads.dart';
import '../app_configuration.dart';
import 'auth_api.dart';

/// Compatibility adapter. All upload UI lives in SDK.
class LogUploadPage extends StatelessWidget {
  const LogUploadPage(
      {super.key, required this.configuration, required this.token});
  final DemoAppConfiguration configuration;
  final String token;
  @override
  Widget build(BuildContext context) => TangeLogUploadPage(
      businessApiHost: IcamAuthApi.host(configuration.environment).toString(),
      appId: configuration.appId,
      packageName: configuration.packageName,
      environmentLabel: configuration.environment.label,
      token: token);
}

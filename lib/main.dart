import 'dart:async';
import 'package:tange_ads/tange_ads.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/demo_host.dart';

export 'ad_demo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(TangeLog.write('App started', source: 'FlutterDemo'));
  await _enableDemoImpressionRecording();
  runApp(const DemoHostApp());
}

Future<void> _enableDemoImpressionRecording() async {
  try {
    await TangeAds.setAdImpressionRecordingEnabled(true);
  } on MissingPluginException {
    return;
  } on PlatformException catch (error) {
    debugPrint('广告曝光记录开启失败（${error.code}）');
  }
}

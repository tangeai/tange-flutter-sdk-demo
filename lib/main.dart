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

// The recording switch is SDK-owned. This compatibility call keeps the
// standalone Demo runnable with a hosted SDK released before the API existed.
Future<void> _enableDemoImpressionRecording() async {
  try {
    await TangeAds.channel.invokeMethod<void>(
        'setAdImpressionRecordingEnabled', {'enabled': true});
  } on MissingPluginException {
    return;
  } on PlatformException catch (error) {
    debugPrint('广告曝光记录开启失败（${error.code}）');
  }
}

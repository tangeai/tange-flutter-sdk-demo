import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads_example/app/demo_lifecycle_log.dart';

void main() {
  const logs = MethodChannel('com.tange.ads/logs');
  testWidgets(
      'focus loss is not background; real cycles log once and dispose removes observer',
      (tester) async {
    final messages = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(logs,
        (call) async {
      messages.add((call.arguments as Map)['message'] as String);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(logs, null));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const DemoLifecycleLog(child: SizedBox()));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(messages.where((m) => m == 'event=app_background'), isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(messages.where((m) => m == 'event=app_background').length, 1);
    expect(messages.where((m) => m == 'event=app_foreground').length, 1);
    await tester.pumpWidget(const SizedBox());
    final count = messages.length;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(messages.length, count);
  });
}

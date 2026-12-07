import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads/tange_ads.dart';
import 'package:tange_ads_example/interstitial_demo.dart';

void main() {
  testWidgets('demo switches autoShow, reuses session, and disposes on exit',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(TangeAds.channel, (call) async {
      calls.add(call);
      return {
        'reason': call.arguments['autoShow'] == true ? 'closed' : 'ready'
      };
    });
    try {
      await tester.pumpWidget(const MaterialApp(home: InterstitialDemoPage()));
      expect(calls, isEmpty);
      await tester.tap(find.byType(SwitchListTile));
      await tester.tap(find.text('执行加载'));
      await tester.pumpAndSettle();
      expect(calls.last.arguments['autoShow'], isFalse);
      expect(calls.last.arguments['placementId'], 'YOUR_INTERSTITIAL_ID');
      final session = calls.last.arguments['sessionId'];
      await tester.tap(find.byType(SwitchListTile));
      await tester.tap(find.text('执行加载'));
      await tester.pumpAndSettle();
      expect(calls.last.arguments['autoShow'], isTrue);
      expect(calls.last.arguments['sessionId'], session);
      expect(calls.where((c) => c.method == 'showInterstitial'), isEmpty);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(calls.last.method, 'disposeInterstitial');
    } finally {
      messenger.setMockMethodCallHandler(TangeAds.channel, null);
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

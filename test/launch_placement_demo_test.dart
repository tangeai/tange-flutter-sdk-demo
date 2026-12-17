import 'package:tange_ads_example/platform/demo_host_channels.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads/tange_ads.dart';
import 'package:tange_ads_example/launch_placement_demo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  final requests = <Completer<Map<String, Object?>>>[];
  var enabled = true;
  setUp(() {
    calls.clear();
    requests.clear();
    enabled = true;
    messenger.setMockMethodCallHandler(
        DemoHostChannels.localAds, (_) async => enabled);
    messenger.setMockMethodCallHandler(SystemChannels.platform_views,
        (call) async => call.method == 'create' ? 1 : null);
    messenger.setMockMethodCallHandler(TangeAds.channel, (call) async {
      calls.add(call);
      if (call.method == 'showLaunch' || call.method == 'startLaunch') {
        final result = Completer<Map<String, Object?>>();
        requests.add(result);
        return result.future;
      }
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(DemoHostChannels.localAds, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    messenger.setMockMethodCallHandler(TangeAds.channel, null);
  });

  for (final mode in LaunchDemoMode.values) {
    testWidgets('$mode edit, confirm once, return, retry, and late completion',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
          home: Builder(
              builder: (context) => Scaffold(
                    body: TextButton(
                        onPressed: () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                                builder: (_) =>
                                    LaunchPlacementDemoPage(mode: mode))),
                        child: const Text('open')),
                  ))));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final field = find.byKey(const Key('launch-demo-placement'));
      final confirm = find.byKey(const Key('launch-demo-confirm'));
      expect(
          tester.widget<TextField>(field).controller!.text, 'YOUR_IOS_SPLASH_ID');
      await tester.enterText(field, ' selected-ad-id ');
      expect(calls, isEmpty);
      final button = tester.widget<FilledButton>(confirm);
      button.onPressed!();
      button.onPressed!();
      await tester.pumpAndSettle();
      expect(requests, hasLength(1));
      expect(calls.first.arguments['placementId'], 'selected-ad-id');
      expect(calls.first.method, 'showLaunch');
      requests.first.complete({'reason': 'closed'});
      await tester.pumpAndSettle();
      expect(
          tester.widget<TextField>(field).controller!.text, ' selected-ad-id ');
      expect(find.text('本次展示结果：closed'), findsOneWidget);

      await tester.enterText(field, '  ');
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      final loads = calls
          .where((c) => c.method == 'showLaunch' || c.method == 'startLaunch')
          .toList();
      expect(loads, hasLength(2));
      expect(loads.last.arguments['placementId'], 'YOUR_IOS_SPLASH_ID');
      requests.last.complete({'reason': 'load_timeout'});
      await tester.pumpAndSettle();
      expect(find.text('本次展示结果：load_timeout'), findsOneWidget);
      enabled = false;
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(requests, hasLength(2));
      expect(find.text('请先在诊断工具中开启本地配置。'), findsOneWidget);
      enabled = true;
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(requests, hasLength(3));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      requests.last.complete({'reason': 'closed'});
      await tester.pumpAndSettle();
      if (mode == LaunchDemoMode.native) {
        expect(find.text('open'), findsOneWidget);
        expect(calls.where((c) => c.method == 'cancelLaunch'), hasLength(1));
      } else {
        expect(field, findsOneWidget);
        expect(calls.where((c) => c.method == 'cancelLaunch'), hasLength(1));
      }
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }
}

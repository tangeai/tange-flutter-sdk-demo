import 'package:tange_ads_example/platform/demo_host_channels.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads/tange_ads.dart';
import 'package:tange_ads_example/ad_demo.dart';
import 'package:tange_ads_example/reward_video_demo.dart';

void main() {
  testWidgets('iOS starts with its own editable placement', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await tester.pumpWidget(const MaterialApp(home: RewardVideoDemoPage()));
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          'YOUR_IOS_REWARDED_ID');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
        '$platform shows only a loaded placement and reports the close outcome',
        (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      final messenger = tester.binding.defaultBinaryMessenger;
      final requests = <MethodCall>[];
      Map<String, Object?>? impression;
      var rewarded = false;
      messenger.setMockMethodCallHandler(TangeAds.channel, (call) async {
        if (call.method == 'getLastAdImpressionInfo') {
          return impression == null
              ? null
              : {
                  ...impression,
                  'shownAtMs': DateTime.now().millisecondsSinceEpoch,
                };
        }
        requests.add(call);
        return call.method == 'loadRewardVideo'
            ? {'reason': 'ready'}
            : {
                'reason': 'closed',
                'rewarded': rewarded,
                if (impression != null) 'impression': impression,
              };
      });
      try {
        await tester.pumpWidget(const MaterialApp(home: RewardVideoDemoPage()));
        final show = find.widgetWithText(OutlinedButton, '展示激励视频');
        final load = find.text('加载激励视频');
        expect(tester.widget<OutlinedButton>(show).onPressed, isNull);
        await tester.tap(load);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'other');
        await tester.pump();
        expect(tester.widget<OutlinedButton>(show).onPressed, isNull);
        for (final earned in [false, true]) {
          impression = earned
              ? {'networkFirmId': '50', 'networkName': '   '}
              : {
                  'networkName': 'Test Network',
                  'networkFirmId': 7,
                  'adSourceId': 'source-a',
                  'topOnPlacementId': 'placement-a',
                  'showId': 'show-a',
                };
          rewarded = earned;
          await tester.tap(load);
          await tester.pumpAndSettle();
          expect(find.text('本次激励视频曝光信息'), findsNothing);
          await tester.tap(show);
          await tester.pumpAndSettle();
          expect(find.text('本次激励视频曝光信息'), findsOneWidget);
          expect(find.text(earned ? '广告渠道：未提供' : '广告渠道：Test Network'),
              findsOneWidget);
          expect(find.text(earned ? '渠道 ID：50' : '渠道 ID：7'), findsOneWidget);
          expect(find.text(earned ? '广告源 ID：未提供' : '广告源 ID：source-a'),
              findsOneWidget);
          expect(find.text(earned ? '聚合广告位 ID：未提供' : '聚合广告位 ID：placement-a'),
              findsOneWidget);
          expect(
              find.text(earned ? '展示 ID：未提供' : '展示 ID：show-a'), findsOneWidget);
          expect(requests.last.method, 'showRewardVideo');
          expect(requests.last.arguments['placementId'], 'other');
          expect(find.text('激励视频加载成功'), findsOneWidget);
          expect(find.text('视频已关闭'), findsOneWidget);
          expect(find.text(earned ? '已收到奖励回调' : '未收到奖励回调'), findsOneWidget);
          expect(tester.widget<OutlinedButton>(show).onPressed, isNull);
        }
        await tester.enterText(find.byType(TextField), 'next');
        await tester.pump();
        expect(find.text('本次激励视频曝光信息'), findsNothing);
        impression = null;
        await tester.tap(load);
        await tester.pumpAndSettle();
        await tester.tap(show);
        await tester.pumpAndSettle();
        expect(find.text('视频已关闭'), findsOneWidget);
        expect(find.text('本次激励视频曝光信息'), findsNothing);
      } finally {
        messenger.setMockMethodCallHandler(TangeAds.channel, null);
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }
  testWidgets('open reward demo, load default or custom ID and cancel on exit',
      (tester) async {
    final calls = <MethodCall>[];
    var pending = Completer<Map<String, String>>();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(DemoHostChannels.localAds,
        (call) async => call.method == 'isEnabled' ? true : null);
    addTearDown(() =>
        messenger.setMockMethodCallHandler(DemoHostChannels.localAds, null));
    messenger.setMockMethodCallHandler(TangeAds.channel, (call) async {
      if (call.method == 'loadRewardVideo') {
        calls.add(call);
        return pending.future;
      }
      if (call.method == 'cancelRewardVideo') calls.add(call);
      return null;
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(TangeAds.channel, null));
    await tester.pumpWidget(const MaterialApp(
      home: DemoApp(
          initiallyReady: true,
          initiallyConsented: true,
          initializeOnEntry: false),
    ));
    await tester.pumpAndSettle();
    final entry = find.text('激励视频演示');
    await tester.scrollUntilVisible(entry, 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.text('激励视频介绍'), findsOneWidget);
    expect(calls, isEmpty);

    final button = find.widgetWithText(FilledButton, '加载激励视频');
    await tester.tap(button);
    await tester.pump();
    expect(calls.single.arguments['placementId'], 'YOUR_ANDROID_REWARDED_ID');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    pending.complete({'reason': 'load_failed', 'errorCode': '4001'});
    await tester.pumpAndSettle();
    expect(find.textContaining('4001'), findsOneWidget);

    final field = find.byType(TextField);
    await tester.enterText(field, '   ');
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.enterText(field, '  custom  ');
    await tester.pump();
    pending = Completer();
    await tester.tap(button);
    await tester.pump();
    expect(calls.last.arguments['placementId'], 'custom');
    pending.complete({'reason': 'ready'});
    await tester.pumpAndSettle();
    expect(find.text('激励视频加载成功'), findsOneWidget);

    pending = Completer();
    await tester.tap(button);
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(calls.last.method, 'cancelRewardVideo');
    final sessions = calls
        .where((c) => c.method == 'loadRewardVideo')
        .map((c) => c.arguments['sessionId'])
        .toList();
    expect(sessions.toSet(), hasLength(3));
    expect(
        calls
            .where((c) => c.method == 'cancelRewardVideo')
            .map((c) => c.arguments['sessionId']),
        sessions.skip(1));
    pending.complete({'reason': 'cancelled'});
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

import 'package:tange_ads_example/platform/demo_host_channels.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads/tange_ads.dart';
import 'package:tange_ads_example/hot_start_demo.dart';

const backgroundButton = Key('hot-start-background');
const blockedButton = Key('hot-start-blocked-page');

Future<void> withDemo(
  WidgetTester tester,
  Future<void> Function(List<MethodCall> calls) body, {
  TargetPlatform platform = TargetPlatform.android,
  Future<Object?> Function(MethodCall)? sdkHandler,
  bool backgroundSuccess = true,
}) async {
  debugDefaultTargetPlatformOverride = platform;
  final calls = <MethodCall>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(TangeAds.channel, (call) async {
    calls.add(call);
    return sdkHandler == null ? null : await sdkHandler(call);
  });
  messenger.setMockMethodCallHandler(
      const MethodChannel('com.tange.ads/hot_start'), (call) async => null);
  messenger.setMockMethodCallHandler(DemoHostChannels.navigation, (call) async {
    calls.add(call);
    return backgroundSuccess;
  });
  try {
    await tester.pumpWidget(const MaterialApp(home: HotStartDemoPage()));
    await tester.pumpAndSettle();
    await body(calls);
  } finally {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    messenger.setMockMethodCallHandler(TangeAds.channel, null);
    messenger.setMockMethodCallHandler(
        const MethodChannel('com.tange.ads/hot_start'), null);
    messenger.setMockMethodCallHandler(DemoHostChannels.navigation, null);
    debugDefaultTargetPlatformOverride = null;
  }
}

void main() {
  testWidgets('Android uses App-owned hot start without resetting its observer',
      (tester) async {
    await withDemo(tester, (calls) async {
      expect(calls, isEmpty);
      await tester.tap(find.byKey(backgroundButton));
      await tester.pumpAndSettle();
      expect(calls.map((c) => c.method), ['moveToBackground']);
      await tester.tap(find.byKey(backgroundButton));
      await tester.pumpAndSettle();
      expect(calls.where((c) => c.method == 'enableHotStart'), isEmpty);
      expect(calls.last.method, 'moveToBackground');
      expect(calls.any((c) => c.method == 'showLaunch'), isFalse);
    });
  });

  testWidgets(
      'protected route works directly, stays blocked, and restores on back',
      (tester) async {
    await withDemo(tester, (calls) async {
      await tester.tap(find.byKey(blockedButton));
      await tester.pumpAndSettle();
      expect(calls.map((c) => c.method), ['setHotStartAllowed']);
      expect(calls.first.arguments['allowed'], isFalse);
      expect(find.byType(HotStartBlockedPage), findsOneWidget);
      expect(find.text(HotStartBlockedPage.exampleCode), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(calls.last.method, 'setHotStartAllowed');
      expect(calls.last.arguments['allowed'], isTrue);
      await tester.tap(find.byKey(backgroundButton));
      await tester.pumpAndSettle();
      expect(calls.last.method, 'moveToBackground');
      expect(calls.where((c) => c.method == 'enableHotStart'), isEmpty);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(calls.any((c) => c.method == 'disableHotStart'), isFalse);
    });
  });

  testWidgets(
      'iPhone explains manual backgrounding without changing the global observer',
      (tester) async {
    await withDemo(tester, platform: TargetPlatform.iOS, (calls) async {
      expect(find.textContaining('热启已默认开启，手动切到后台'), findsOneWidget);
      await tester.tap(find.byKey(backgroundButton));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(find.text('热启已开启。请上滑回到桌面或按 Home，等待至少 3 秒后再返回。'), findsOneWidget);
    });
  });

  testWidgets('failed admission change never opens protected page',
      (tester) async {
    await withDemo(tester, sdkHandler: (call) async {
      if (call.method == 'setHotStartAllowed') {
        throw PlatformException(code: 'test_failure');
      }
      return null;
    }, (calls) async {
      await tester.tap(find.byKey(blockedButton));
      await tester.pumpAndSettle();
      expect(find.byType(HotStartBlockedPage), findsNothing);
      expect(calls.map((c) => c.method), ['setHotStartAllowed']);
      expect(find.textContaining('操作失败：'), findsOneWidget);
      expect(tester.widget<OutlinedButton>(find.byKey(blockedButton)).onPressed,
          isNotNull);
    });
  });

  testWidgets('leaving during admission change restores the App default',
      (tester) async {
    final pending = Completer<Object?>();
    await withDemo(tester, sdkHandler: (call) async {
      if (call.method == 'setHotStartAllowed') return pending.future;
      return null;
    }, (calls) async {
      await tester.tap(find.byKey(blockedButton));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      pending.complete(null);
      await tester.pumpAndSettle();
      expect(calls.map((c) => c.method),
          ['setHotStartAllowed', 'setHotStartAllowed']);
      expect(calls.last.arguments['allowed'], isTrue);
      expect(find.byType(HotStartBlockedPage), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets(
      'a refused background move explains fallback and remains retryable',
      (tester) async {
    await withDemo(tester, backgroundSuccess: false, (calls) async {
      await tester.tap(find.byKey(backgroundButton));
      await tester.pumpAndSettle();
      expect(find.textContaining('未能切到后台，请按 Home 或上滑回到桌面'), findsOneWidget);
      expect(
          tester.widget<FilledButton>(find.byKey(backgroundButton)).onPressed,
          isNotNull);
      await tester.tap(find.byKey(blockedButton));
      await tester.pumpAndSettle();
      expect(find.byType(HotStartBlockedPage), findsOneWidget);
    });
  });
}

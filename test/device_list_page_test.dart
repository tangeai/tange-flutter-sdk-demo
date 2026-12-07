import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads/tange_ads.dart';
import 'package:tange_ads_example/app/auth_api.dart';
import 'package:tange_ads_example/app/device_api.dart';
import 'package:tange_ads_example/app/device_list_page.dart';
import 'package:tange_ads_example/app_configuration.dart';

class DeviceApiFake extends DemoDeviceApi {
  final calls = <int>[];
  void Function(DevicePage)? update;
  Future<DevicePage> Function(int) next =
      (_) async => const DevicePage([], 0, 0);
  @override
  Future<DevicePage> fetch(HostSession session,
      {int offset = 0, int limit = 20, void Function(DevicePage)? onUpdate}) {
    update = onUpdate;
    calls.add(offset);
    return next(offset);
  }
}

void main() {
  final session = HostSession(
      userId: '42',
      token: 'test-only',
      nickname: '',
      configuration: DemoAppConfiguration.preset(DemoApiEnvironment.test));
  Future<void> show(WidgetTester tester, DeviceApiFake api,
      {bool ready = true, Future<void> Function()? retry}) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: DeviceListPage(
                session: session,
                api: api,
                adsReady: ready,
                onRetryAds: retry ?? () async {}))));
    await tester.pumpAndSettle();
  }

  Future<void> refresh(WidgetTester tester) async {
    await tester
        .widget<RefreshIndicator>(find.byType(RefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();
  }

  pageTest('ad is last, stable across refresh, and first for an empty list',
      (tester) async {
    final api = DeviceApiFake()
      ..next = (_) async =>
          const DevicePage([DemoDevice(id: 'a', name: 'Door')], 1, 1);
    await show(tester, api);
    final before =
        tester.widget<TangeNativeAdView>(find.byType(TangeNativeAdView));
    final supportsFooter = TangeNativeAdStyle.values
        .any((style) => style.platformValue == 'media_with_footer');
    expect(before.style.platformValue,
        supportsFooter ? 'media_with_footer' : 'title_top_image_bottom');
    expect(before.placementId, isNull);
    final banner = find.byKey(const Key('device-list-banner'));
    expect(banner, findsOneWidget);
    expect(
        find.ancestor(of: banner, matching: find.byType(SingleChildScrollView)),
        findsNothing);
    final column = tester.widget<Column>(find
        .ancestor(
            of: find.byType(TangeNativeAdView), matching: find.byType(Column))
        .first);
    expect(column.children.last, isA<TangeNativeAdView>());
    expect(find.text('Door'), findsOneWidget);
    api.next = (_) async => const DevicePage([], 0, 0);
    await refresh(tester);
    final after =
        tester.widget<TangeNativeAdView>(find.byType(TangeNativeAdView));
    expect(after.key, before.key);
    expect(after.refreshToken, before.refreshToken + 1);
    final emptyColumn = tester.widget<Column>(find
        .ancestor(
            of: find.byType(TangeNativeAdView), matching: find.byType(Column))
        .first);
    expect(emptyColumn.children, hasLength(1));
    expect(find.text('Door'), findsNothing);
    expect(
        tester
            .widget<SingleChildScrollView>(
                find.byKey(const Key('device-scroll')))
            .physics,
        isA<AlwaysScrollableScrollPhysics>());
  });
  pageTest('failed device refresh retains rows and still reloads ad',
      (tester) async {
    final api = DeviceApiFake()
      ..next = (_) async =>
          const DevicePage([DemoDevice(id: 'a', name: 'Door')], 1, 1);
    await show(tester, api);
    api.next = (_) async => throw const DeviceListException('Offline');
    await refresh(tester);
    expect(find.text('Door'), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);
    expect(
        tester
            .widget<TangeNativeAdView>(find.byType(TangeNativeAdView))
            .refreshToken,
        1);
  });
  pageTest('new refresh supersedes in-flight load more; disposal is safe',
      (tester) async {
    final api = DeviceApiFake()
      ..next = (_) async =>
          const DevicePage([DemoDevice(id: 'a', name: 'Old')], 2, 1);
    await show(tester, api);
    final old = Completer<DevicePage>();
    api.next = (_) => old.future;
    await tester.tap(find.text('加载更多设备'));
    await tester.pump();
    final staleUpdate = api.update;
    api.next =
        (_) async => const DevicePage([DemoDevice(id: 'b', name: 'New')], 1, 1);
    await refresh(tester);
    staleUpdate
        ?.call(const DevicePage([DemoDevice(id: 'c', name: 'Stale')], 2, 2));
    old.complete(const DevicePage([DemoDevice(id: 'c', name: 'Stale')], 2, 2));
    await tester.pumpAndSettle();
    expect(find.text('New'), findsOneWidget);
    expect(find.text('Old'), findsNothing);
    expect(find.text('Stale'), findsNothing);
    final pending = Completer<DevicePage>();
    api.next = (_) => pending.future;
    final future = tester
        .widget<RefreshIndicator>(find.byType(RefreshIndicator))
        .onRefresh();
    await tester.pumpWidget(const SizedBox());
    pending.complete(const DevicePage([], 0, 0));
    await future;
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
  pageTest('ads wait for initialization; retry does not block device loading',
      (tester) async {
    final api = DeviceApiFake();
    var retries = 0;
    await show(tester, api, ready: false, retry: () async {
      retries++;
    });
    expect(find.byType(TangeNativeAdView), findsNothing);
    expect(find.byKey(const Key('device-list-banner')), findsNothing);
    await refresh(tester);
    expect(api.calls, [0, 0]);
    expect(retries, 1);
  });
  pageTest(
      'partial details update the list before completion; failures stay non-blocking',
      (tester) async {
    final api = DeviceApiFake();
    await show(tester, api, ready: false);
    final pending = Completer<DevicePage>();
    api.next = (_) => pending.future;
    final refreshFuture = tester
        .widget<RefreshIndicator>(find.byType(RefreshIndicator))
        .onRefresh();
    api.update?.call(const DevicePage(
        [DemoDevice(id: 'a', name: 'Door', online: true)], 1, 1,
        detailsUpdating: true));
    await tester.pump();
    expect(find.text('Door'), findsOneWidget);
    expect(find.text('在线'), findsOneWidget);
    pending.complete(const DevicePage(
        [DemoDevice(id: 'a', name: 'Door', online: true)], 1, 1,
        detailsIncomplete: true));
    await refreshFuture;
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('device-details-warning')), findsOneWidget);
    expect(find.text('Door'), findsOneWidget);
  });
}

void pageTest(String name, Future<void> Function(WidgetTester) body) {
  testWidgets(name, (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
      await body(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

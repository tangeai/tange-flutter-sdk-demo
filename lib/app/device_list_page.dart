import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:tange_ads/tange_ads.dart';

import 'auth_api.dart';
import 'device_api.dart';
import 'device_card.dart';
import 'device_information_page.dart';
import 'demo_routes.dart';

class DeviceListPage extends StatefulWidget {
  const DeviceListPage(
      {super.key,
      required this.session,
      required this.adsReady,
      this.bannerPlacementId,
      required this.onRetryAds,
      this.onAuthenticationExpired,
      this.api});
  final HostSession session;
  final DemoDeviceApi? api;
  final bool adsReady;
  final String? bannerPlacementId;
  final Future<void> Function() onRetryAds;
  final VoidCallback? onAuthenticationExpired;
  @override
  State<DeviceListPage> createState() => DeviceListPageState();
}

class DeviceListPageState extends State<DeviceListPage>
    with RouteAware, WidgetsBindingObserver {
  late final DemoDeviceApi _api = widget.api ?? DemoDeviceApi();
  // Older published SDKs used by the standalone Demo only have the list style.
  static final _adStyle = TangeNativeAdStyle.values.firstWhere(
    (style) => style.platformValue == 'media_with_footer',
    orElse: () => TangeNativeAdStyle.titleTopImageBottom,
  );
  final _adKey = GlobalKey();
  List<DemoDevice> _devices = [];
  int _offset = 0, _total = 0, _generation = 0, _adRefresh = 0;
  bool _loading = true;
  bool _detailsIncomplete = false;
  String? _error;
  ModalRoute<void>? _listRoute;
  TangeInterstitialController? _returnAd;
  int _visit = 0;
  bool _detailOpen = false, _detailEntered = false, _displayPending = false;

  // Public business IDs from the reference apps; third-party placement IDs,
  // switches and frequency limits are resolved by the SDK's server config.
  String get _returnPlacement {
    const override =
        String.fromEnvironment('TANGE_DEVICE_LIST_INTERSTITIAL_AD_ID');
    if (override.trim().isNotEmpty) return override.trim();
    return defaultTargetPlatform == TargetPlatform.iOS
        ? 'YOUR_IOS_RETURN_INTERSTITIAL_ID'
        : 'YOUR_ANDROID_RETURN_INTERSTITIAL_ID';
  }

  void _adLog(String event) => unawaited(
      TangeLog.write(event, source: 'FlutterDemo/DeviceReturnInterstitial')
          .catchError((Object _) {}));

  /// Call before opening native host tools, which Flutter routes cannot see.
  Future<void> cancelPendingInterstitial() async {
    ++_visit;
    _displayPending = false;
    final old = _returnAd;
    _returnAd = null;
    if (old != null) {
      _adLog('cancelled navigation_changed');
      try {
        await old.dispose();
      } on Object {
        _adLog('dispose_failed');
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of<void>(context);
    if (_listRoute != route) {
      demoRouteObserver.unsubscribe(this);
      _listRoute = route;
      if (route != null) demoRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() {
    if (_displayPending) unawaited(cancelPendingInterstitial());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _displayPending) {
      unawaited(cancelPendingInterstitial());
    }
  }

  @override
  void didUpdateWidget(covariant DeviceListPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.token != widget.session.token ||
        oldWidget.session.configuration != widget.session.configuration ||
        (oldWidget.adsReady && !widget.adsReady)) {
      unawaited(cancelPendingInterstitial());
    } else if (!oldWidget.adsReady && widget.adsReady && _detailEntered) {
      unawaited(_preload(_visit));
    }
  }

  Future<void> _preload(int visit) async {
    if (!mounted ||
        !_detailEntered ||
        visit != _visit ||
        !widget.adsReady ||
        _returnAd != null) {
      return;
    }
    final ad =
        _returnAd = TangeInterstitialController(placementId: _returnPlacement);
    _adLog('preload_started visit=$visit placement=$_returnPlacement');
    try {
      final result = await ad.load(autoShow: false);
      if (mounted && visit == _visit) {
        _adLog('preload_finished visit=$visit reason=${result.reason} '
            'errorCode=${result.errorCode ?? ""} message=${result.message ?? ""}');
      }
    } on Object {
      if (mounted && visit == _visit) _adLog('preload_failed visit=$visit');
    }
  }

  Future<void> _openDevice(DemoDevice device) async {
    if (_detailOpen || _listRoute?.isCurrent != true) return;
    _detailOpen = true; // Guard repeated taps before the first async boundary.
    await cancelPendingInterstitial();
    if (!mounted || _listRoute?.isCurrent != true) {
      _detailOpen = false;
      return;
    }
    final visit = _visit;
    final route = MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/device-information'),
        builder: (_) => DeviceInformationPage(
            device: device,
            onOpened: () {
              _detailEntered = true;
              unawaited(_preload(visit));
            }));
    _adLog('detail_opened visit=$visit');
    await Navigator.of(context).push(route);
    // Wait for the reverse transition, including iOS interactive back gestures.
    await route.completed;
    _detailOpen = false;
    _detailEntered = false;
    if (!mounted ||
        visit != _visit ||
        _listRoute?.isCurrent != true ||
        !widget.adsReady) {
      return;
    }
    final ad = _returnAd;
    if (ad == null) {
      _adLog('return_skipped visit=$visit reason=not_preloaded');
      return;
    }
    _displayPending = true;
    _adLog('detail_returned show_requested visit=$visit');
    try {
      final result = await ad.load(autoShow: true);
      if (mounted && visit == _visit) {
        _adLog(
            'show_finished visit=$visit reason=${result.reason} shown=${result.shown} '
            'errorCode=${result.errorCode ?? ""} message=${result.message ?? ""}');
      }
    } on Object {
      if (mounted && visit == _visit) _adLog('show_failed visit=$visit');
    } finally {
      if (identical(_returnAd, ad)) {
        _displayPending = false;
        _returnAd = null;
      }
      try {
        // Dispose only detaches this visit's Flutter session. The SDK keeps the
        // process-scoped placement singleton and its close-triggered preload.
        await ad.dispose();
      } on Object {
        _adLog('dispose_failed');
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    ++_generation;
    demoRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    unawaited(cancelPendingInterstitial());
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    final generation = ++_generation;
    final onExpired = widget.onAuthenticationExpired;
    setState(() {
      _loading = true;
      _error = null;
      _detailsIncomplete = false;
    });
    void apply(DevicePage page) {
      if (!mounted || generation != _generation) return;
      setState(() {
        final rows = <String, DemoDevice>{
          if (more)
            for (final d in _devices) d.id: d,
          for (final d in page.devices) d.id: d,
        };
        _devices = rows.values.toList();
        _offset = page.nextOffset;
        _total = page.total;
        _detailsIncomplete = page.detailsIncomplete;
      });
    }

    try {
      final page = await _api.fetch(widget.session,
          offset: more ? _offset : 0, onUpdate: apply);
      apply(page);
    } on HostSessionExpired catch (error) {
      if (mounted && generation == _generation) {
        ++_generation; // Ignore late optional query updates after invalidation.
        setState(() {
          _devices = [];
          _total = 0;
          _loading = false;
          _error = error.message;
        });
        onExpired?.call();
      }
    } on Object catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _error =
            error is DeviceListException ? error.message : '获取设备失败，请重试');
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _refresh() async {
    // SDK owns replacement, timeout and disposal. One token change = one reload.
    setState(() => _adRefresh++);
    await Future.wait([_load(), if (!widget.adsReady) widget.onRetryAds()]);
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(children: [
              Text('我的设备', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(width: 8),
              Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(20)),
                  child: Text('$_total 台',
                      style: Theme.of(context).textTheme.labelMedium)),
              const Spacer(),
              const Text('下拉刷新', style: TextStyle(color: Colors.grey)),
            ])),
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        if (_detailsIncomplete && !_loading)
          const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Text('部分设备信息暂未更新，下拉可重试',
                  key: Key('device-details-warning'),
                  style: TextStyle(color: Colors.grey, fontSize: 12))),
        if (_error != null)
          Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_error!,
                  key: const Key('device-error'),
                  style:
                      TextStyle(color: Theme.of(context).colorScheme.error))),
        if (_devices.isEmpty && !_loading && _error == null)
          const Padding(
              padding: EdgeInsets.all(12), child: Text('暂无设备，下拉可刷新设备和广告')),
        Expanded(
            child: RefreshIndicator(
          onRefresh: _refresh,
          child: SingleChildScrollView(
            key: const Key('device-scroll'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(children: [
              for (final device in _devices)
                DeviceCard(
                    key: ValueKey(device.id),
                    device: device,
                    onTap: () => unawaited(_openDevice(device))),
              if (_offset < _total)
                TextButton(
                    onPressed: _loading ? null : () => _load(more: true),
                    child: const Text('加载更多设备')),
              // This is the final list item, including when there are zero devices.
              if (widget.adsReady)
                TangeNativeAdView(
                    key: _adKey, style: _adStyle, refreshToken: _adRefresh),
            ]),
          ),
        )),
        if (widget.adsReady)
          TangeBannerAdView(
              key: const Key('device-list-banner'),
              placementId: widget.bannerPlacementId,
              refreshToken: _adRefresh),
      ]);
}

// The standalone Demo also builds against 0.4.1-beta.1. Dart resolves the
// imported SDK constructor first. On the older package only, the call resolves
// to this extension and leaves the space above the navigation bar collapsed.
extension _HostedBannerFallback on DeviceListPageState {
  // ignore: non_constant_identifier_names, unused_element
  Widget TangeBannerAdView(
          {required Key key,
          required String? placementId,
          required int refreshToken}) =>
      SizedBox.shrink(key: key);
}

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tange_ads/tange_ads.dart';

import 'app_configuration.dart';
import 'app/launch_branding.dart';
import 'app/local_demo_ads.dart';
import 'app/alternate_native_ad_page.dart';
import 'app/auth_api.dart';
import 'app/configuration_restart_page.dart';
import 'app/demo_host.dart';
import 'app/session_store.dart';
import 'app/device_api.dart';
import 'app/device_list_page.dart';
import 'hot_start_demo.dart';
import 'interstitial_demo.dart';
import 'reward_video_demo.dart';
import 'custom_launch_demo.dart';
import 'launch_placement_demo.dart';

@immutable
class ColdStartDemoConfig {
  const ColdStartDemoConfig({
    required this.enabled,
    required this.consentAccepted,
    this.environment = DemoApiEnvironment.test,
    this.appId = 'YOUR_TEST_APP_ID',
    this.openApiHost = 'https://openapi-test.tange365.com',
    this.packageName = 'com.tange365.icam365',
    this.userId = 0,
    this.token = '',
  });

  const ColdStartDemoConfig.fromEnvironment()
      : enabled = const bool.fromEnvironment(
          'TANGE_AD_COLD_START',
          defaultValue: false,
        ),
        consentAccepted = const bool.fromEnvironment(
          'TANGE_AD_CONSENT',
          defaultValue: false,
        ),
        environment = DemoApiEnvironment.test,
        userId = 0,
        token = '',
        appId = const String.fromEnvironment(
          'TANGE_AD_APP_ID',
          defaultValue: 'YOUR_TEST_APP_ID',
        ),
        openApiHost = const String.fromEnvironment(
          'TANGE_AD_OPEN_API_HOST',
          defaultValue: 'https://openapi-test.tange365.com',
        ),
        packageName = const String.fromEnvironment(
          'TANGE_AD_PACKAGE_NAME',
          defaultValue: 'com.tange365.icam365',
        );

  final bool enabled;
  final bool consentAccepted;
  final DemoApiEnvironment environment;
  final String appId;
  final String openApiHost;
  final String packageName;
  final int userId;
  final String token;

  bool get testMode => environment == DemoApiEnvironment.test;

  DemoAppConfiguration get appConfiguration => DemoAppConfiguration(
        environment: environment,
        appId: appId,
        packageName: packageName,
        resolvedOpenApiHost: openApiHost,
      );

  ColdStartDemoConfig withAppConfiguration(
    DemoAppConfiguration configuration,
  ) =>
      ColdStartDemoConfig(
        enabled: enabled,
        consentAccepted: consentAccepted,
        environment: configuration.environment,
        appId: configuration.appId,
        openApiHost: configuration.openApiHost,
        packageName: configuration.packageName,
        userId: userId,
        token: token,
      );

  String? get validationMessage {
    if (!consentAccepted) {
      return '需要用户明确同意隐私政策后才能请求广告';
    }
    return null;
  }
}

class ColdStartDemo extends StatefulWidget {
  const ColdStartDemo({
    super.key,
    this.config = const ColdStartDemoConfig.fromEnvironment(),
    this.accountLabel,
    this.session,
    this.deviceApi,
    this.onLogout,
    this.onAuthenticationExpired,
    this.onConfigurationChanged,
    this.initializeAds,
    this.initialInitializationError,
  });

  final ColdStartDemoConfig config;
  final String? accountLabel;
  final HostSession? session;
  final DemoDeviceApi? deviceApi;
  final VoidCallback? onLogout;
  final VoidCallback? onAuthenticationExpired;
  final Future<void> Function(DemoAppConfiguration)? onConfigurationChanged;
  final Future<void> Function(DemoAppConfiguration, bool retry)? initializeAds;
  final Object? initialInitializationError;

  @override
  State<ColdStartDemo> createState() => _ColdStartDemoState();
}

class _ColdStartDemoState extends State<ColdStartDemo> {
  bool _started = false;
  bool _finished = false;
  bool _ready = false;
  bool _embeddedSupported = false;
  TangeLaunchController? _embeddedLaunch;
  String _status = '冷启动广告准备中';

  @override
  void initState() {
    super.initState();
    if (widget.config.enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  Future<void> _start() async {
    if (!mounted || _started) return;
    _started = true;

    final validationMessage = widget.config.validationMessage;
    if (validationMessage != null) {
      _finish('冷启动广告未执行：$validationMessage');
      return;
    }
    if (widget.initialInitializationError != null) {
      _finish('冷启动广告跳过：${widget.initialInitializationError}');
      return;
    }

    try {
      if (widget.initializeAds != null) {
        await widget.initializeAds!(widget.config.appConfiguration, false);
      } else {
        await TangeAds.initialize(TangeSdkOptions(
          appId: widget.config.appId,
          testMode: widget.config.testMode,
          environment: widget.config.appConfiguration.serviceEnvironment,
          packageName: widget.config.packageName,
          userId: widget.config.userId,
          token: widget.config.token,
        ));
      }
      if (!mounted) return;
      _embeddedSupported = await TangeAds.supportsEmbeddedSplash();
      if (!mounted) return;
      _ready = true;
      if (defaultTargetPlatform == TargetPlatform.android) {
        if (!_embeddedSupported) {
          _finish('冷启动广告跳过：当前 SDK 不支持嵌入式开屏');
          return;
        }
        _embeddedLaunch = TangeLaunchController();
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
        if (!mounted) return;
      }
      setState(() => _status = 'SDK 已初始化，正在展示冷启动广告');

      const options = TangeLaunchOptions();
      final result = await (_embeddedLaunch?.start(options) ??
          TangeAds.showLaunch(
            options,
            sessionId: 'cold_start_demo',
            brandTitle: AppLaunchBranding.title,
            logoAsset: AppLaunchBranding.logoAsset,
            backgroundAsset: AppLaunchBranding.backgroundAsset,
          ));
      if (!mounted) return;
      _finish('冷启动广告完成：${result.reason}');
    } on Object catch (error) {
      if (!mounted) return;
      if (error is PlatformException && error.code == 'authentication_failed') {
        widget.onAuthenticationExpired?.call();
      }
      _finish('冷启动广告跳过：$error');
    }
  }

  void _releaseEmbeddedLaunch() {
    if (_embeddedLaunch == null) return;
    _embeddedLaunch!.dispose();
    _embeddedLaunch = null;
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  }

  @override
  void dispose() {
    _releaseEmbeddedLaunch();
    super.dispose();
  }

  void _finish(String status) {
    unawaited(TangeLog.write(status, source: 'FlutterDemo/ColdStart'));
    if (!mounted) return;
    _releaseEmbeddedLaunch();
    setState(() {
      _status = status;
      _finished = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.config.enabled) {
      return DemoApp(
          config: widget.config,
          initializeAds: widget.initializeAds,
          initializeOnEntry: widget.initialInitializationError == null,
          initialStatus: widget.initialInitializationError == null
              ? '冷热启广告位由 SDK 内置，渠道参数从服务端加载'
              : '广告初始化失败：${widget.initialInitializationError}',
          initiallyConsented: widget.config.consentAccepted,
          accountLabel: widget.accountLabel,
          session: widget.session,
          deviceApi: widget.deviceApi,
          onLogout: widget.onLogout,
          onAuthenticationExpired: widget.onAuthenticationExpired,
          onConfigurationChanged: widget.onConfigurationChanged);
    }
    if (_finished) {
      return DemoApp(
        config: widget.config,
        initializeAds: widget.initializeAds,
        initiallyConsented: widget.config.consentAccepted,
        initiallyReady: _ready,
        initializeOnEntry: false,
        initialEmbeddedSupported: _embeddedSupported,
        initialStatus: _status,
        accountLabel: widget.accountLabel,
        session: widget.session,
        deviceApi: widget.deviceApi,
        onLogout: widget.onLogout,
        onAuthenticationExpired: widget.onAuthenticationExpired,
        onConfigurationChanged: widget.onConfigurationChanged,
      );
    }
    return Scaffold(
      body: AppLaunchBackground(
        child: Stack(fit: StackFit.expand, children: [
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const CircularProgressIndicator(strokeWidth: 2),
                  const SizedBox(height: 16),
                  Text(_status, textAlign: TextAlign.center),
                ]),
              ),
            ),
          ),
          if (_embeddedLaunch != null)
            TangeSplashView(controller: _embeddedLaunch!),
        ]),
      ),
    );
  }
}

class DemoApp extends StatefulWidget {
  const DemoApp({
    super.key,
    this.config = const ColdStartDemoConfig.fromEnvironment(),
    this.initiallyConsented = false,
    this.initiallyReady = false,
    this.initializeOnEntry = true,
    this.initialEmbeddedSupported = false,
    this.initialStatus = '冷热启广告位由 SDK 内置，渠道参数从服务端加载',
    this.accountLabel,
    this.session,
    this.deviceApi,
    this.onLogout,
    this.onAuthenticationExpired,
    this.onConfigurationChanged,
    this.initializeAds,
    this.mixedSplashPlacementId =
        const String.fromEnvironment('TANGE_MIXED_SPLASH_AD_ID'),
  });

  final ColdStartDemoConfig config;
  final bool initiallyConsented;
  final bool initiallyReady;
  final bool initializeOnEntry;
  final bool initialEmbeddedSupported;
  final String initialStatus;
  final String? accountLabel;
  final HostSession? session;
  final DemoDeviceApi? deviceApi;
  final VoidCallback? onLogout;
  final VoidCallback? onAuthenticationExpired;
  final Future<void> Function(DemoAppConfiguration)? onConfigurationChanged;
  final Future<void> Function(DemoAppConfiguration, bool retry)? initializeAds;
  final String mixedSplashPlacementId;

  @override
  State<DemoApp> createState() => _DemoAppState();
}

class _DemoAppState extends State<DemoApp> with WidgetsBindingObserver {
  late ColdStartDemoConfig config;
  DemoAppConfiguration? activeConfiguration;
  late bool consent;
  late bool ready;
  late bool embeddedSupported;
  bool busy = false;
  bool _localAdsEnabled = false;
  String _localMixedSplashPlacementId = '';
  int _localAdsRead = 0;
  bool get _canOpenLocalDemo => ready && _localAdsEnabled && !busy;
  String get _mixedSplashPlacementId {
    final configured = widget.mixedSplashPlacementId.trim();
    return configured.isNotEmpty ? configured : _localMixedSplashPlacementId;
  }

  int _tab = 0;
  late String status;
  bool hotStartReady = false;
  bool _hotStartStarted = false;
  final _devicePageKey = GlobalKey<DeviceListPageState>();

  String? get _alternateNativePlacement {
    const override = String.fromEnvironment('TANGE_ALTERNATE_NATIVE_AD_ID');
    if (override.trim().isNotEmpty) return override.trim();
    return defaultTargetPlatform == TargetPlatform.iOS
        ? 'YOUR_IOS_NATIVE_ID'
        : 'YOUR_ANDROID_NATIVE_ID';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshLocalAds());
    config = widget.config;
    consent = widget.initiallyConsented;
    ready = widget.initiallyReady;
    if (ready) activeConfiguration = config.appConfiguration;
    embeddedSupported = widget.initialEmbeddedSupported;
    status = widget.initialStatus;
    // ColdStartDemo creates this page only after its cold launch finishes.
    if (ready) unawaited(_enableDefaultHotStart());
    if (widget.initializeOnEntry &&
        !ready &&
        widget.session != null &&
        consent) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) initialize(retry: false);
      });
    }
  }

  Future<void> _refreshLocalAds() async {
    final read = ++_localAdsRead;
    if (_localAdsEnabled || _localMixedSplashPlacementId.isNotEmpty) {
      setState(() {
        _localAdsEnabled = false;
        _localMixedSplashPlacementId = '';
      });
    }
    final enabled = await LocalDemoAds.isEnabled();
    final mixedPlacement =
        enabled ? await LocalDemoAds.mixedSplashPlacementId() : '';
    if (mounted && read == _localAdsRead) {
      setState(() {
        _localAdsEnabled = enabled;
        _localMixedSplashPlacementId = mixedPlacement;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refreshLocalAds());
  }

  @override
  void didUpdateWidget(covariant DemoApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.config.appConfiguration == oldWidget.config.appConfiguration &&
        config.appConfiguration == oldWidget.config.appConfiguration) {
      config = config.withAppConfiguration(widget.config.appConfiguration);
      if (ready) activeConfiguration = config.appConfiguration;
    }
  }

  Future<void> _enableDefaultHotStart() async {
    if (_hotStartStarted) return;
    _hotStartStarted = true;
    try {
      await TangeAds.setHotStartAllowed(true);
      if (!mounted) return;
      await TangeAds.enableHotStart(const TangeHotStartOptions(
        minimumBackgroundDuration: Duration(seconds: 3),
      ));
      if (!mounted) {
        await TangeAds.disableHotStart();
        return;
      }
      setState(() => hotStartReady = true);
    } on Object catch (error) {
      _hotStartStarted = false;
      if (mounted) setState(() => status = '$status\n热启开启失败：$error');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_hotStartStarted) {
      unawaited(TangeAds.disableHotStart().catchError((Object _) {}));
    }
    super.dispose();
  }

  Future<void> initialize({bool retry = true}) async {
    if (busy || ready || !consent) return;
    final initializingConfiguration = config.appConfiguration;
    setState(() {
      busy = true;
      status = '正在初始化';
    });
    try {
      if (widget.initializeAds != null) {
        await widget.initializeAds!(config.appConfiguration, retry);
      } else {
        await TangeAds.initialize(TangeSdkOptions(
          appId: config.appId.trim(),
          testMode: config.testMode,
          environment: config.appConfiguration.serviceEnvironment,
          packageName: config.packageName,
          userId: config.userId,
          token: config.token,
        ));
      }
      final embedded = await TangeAds.supportsEmbeddedSplash();
      if (mounted) {
        setState(() {
          ready = true;
          activeConfiguration = initializingConfiguration;
          embeddedSupported = embedded;
          status = '初始化成功';
        });
        await _enableDefaultHotStart();
      }
    } on Object catch (error) {
      if (error is PlatformException && error.code == 'authentication_failed') {
        widget.onAuthenticationExpired?.call();
      }
      if (mounted) {
        setState(() => status = error is PlatformException &&
                error.code == 'initialization_not_started'
            ? '未初始化：${error.message ?? error.code}'
            : error is PlatformException &&
                    error.code == 'initialization_failed'
                ? 'TopOn 初始化失败：${error.message ?? error.code}'
                : error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> showDiagnostics() async {
    await _devicePageKey.currentState?.cancelPendingInterstitial();
    if (!mounted) return;
    setState(() => busy = true);
    try {
      await TangeAds.setHotStartAllowed(false);
      await TangeDiagnostics.show(TangeDiagnosticsOptions(
        scope: TangeAdConfigScope(
            openApiHost: config.appConfiguration.openApiHost,
            appId: config.appId,
            packageName: config.packageName,
            userId: config.userId),
        environment: config.appConfiguration.environment.name,
        businessApiHost:
            IcamAuthApi.host(config.appConfiguration.environment).toString(),
        token: config.token,
      ));
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('无法打开诊断工具，请重试')));
      }
    } finally {
      if (mounted) {
        await _refreshLocalAds();
        await TangeAds.setHotStartAllowed(true);
        if (mounted) setState(() => busy = false);
      }
    }
  }

  Future<void> configureApp() async {
    await _devicePageKey.currentState?.cancelPendingInterstitial();
    if (!mounted) return;
    final configuration = await Navigator.of(context)
        .push<DemoAppConfiguration>(MaterialPageRoute(
      builder: (_) => DemoAppConfigurationPage(
        initialConfiguration: config.appConfiguration,
      ),
    ));
    if (!mounted || configuration == null) return;
    if (configuration != config.appConfiguration) {
      if (widget.onConfigurationChanged != null) {
        await widget.onConfigurationChanged!(configuration);
      } else {
        if (!mounted) return;
        unawaited(Navigator.of(context).pushAndRemoveUntil<void>(
          MaterialPageRoute(
              builder: (_) => ConfigurationRestartPage(
                    reload: () async => runApp(const DemoHostApp()),
                    prepare: () async {
                      await Future.wait([
                        HostSessionStore().clear(),
                        TangeAds.setHotStartAllowed(false),
                        TangeAds.disableHotStart(),
                        TangeAds.updateUserInfo(userId: 0, token: ''),
                      ]);
                    },
                  )),
          (_) => false,
        ));
      }
      return;
    }
    setState(() {
      config = config.withAppConfiguration(configuration);
      status = '应用配置已保存，配置未变更';
    });
  }

  Future<void> showAlternateNativeAd() async {
    final placement = _alternateNativePlacement;
    if (!ready || busy) return;
    await _devicePageKey.currentState?.cancelPendingInterstitial();
    if (!mounted) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(
      settings: const RouteSettings(name: '/alternate-native-ad'),
      builder: (_) => AlternateNativeAdPage(placementId: placement),
    ));
  }

  Future<void> showMixedSplash() async {
    final placement = _mixedSplashPlacementId;
    if (!_canOpenLocalDemo || placement.isEmpty) return;
    setState(() => busy = true);
    try {
      await _devicePageKey.currentState?.cancelPendingInterstitial();
      await TangeAds.setHotStartAllowed(false);
      if (!mounted) return;
      final result = await showBrandedFullscreen(TangeLaunchOptions(
        placementId: placement,
        loadTimeout: const Duration(seconds: 15),
      ));
      if (mounted) setState(() => status = '开屏自渲染：${result.reason}');
    } on Object catch (error) {
      if (mounted) setState(() => status = '开屏自渲染失败：$error');
    } finally {
      if (mounted) {
        try {
          await TangeAds.setHotStartAllowed(true);
        } finally {
          if (mounted) setState(() => busy = false);
        }
      }
    }
  }

  Future<void> customLaunch() async {
    await _openLaunchDemo(const CustomLaunchDemoPage());
  }

  Future<void> _openLaunchDemo(Widget page) async {
    if (!_canOpenLocalDemo) return;
    setState(() => busy = true);
    try {
      await _devicePageKey.currentState?.cancelPendingInterstitial();
      await TangeAds.setHotStartAllowed(false);
      if (!mounted) return;
      await Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => page,
      ));
    } on Object catch (error) {
      if (mounted) setState(() => status = '打开开屏演示失败：$error');
    } finally {
      if (mounted) {
        if (ready) await TangeAds.setHotStartAllowed(true);
        if (mounted) setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(
              widget.session != null && _tab == 0 ? '设备列表' : 'Tange 广告 SDK'),
          actions: [
            if (widget.onLogout != null)
              IconButton(
                tooltip: '退出登录',
                onPressed: busy
                    ? null
                    : () async {
                        await _devicePageKey.currentState
                            ?.cancelPendingInterstitial();
                        if (mounted) widget.onLogout?.call();
                      },
                icon: const Icon(Icons.logout),
              ),
            if (widget.session == null || _tab == 1)
              IconButton(
                  tooltip: '应用配置',
                  icon: const Icon(Icons.tune),
                  onPressed: busy ? null : configureApp),
            if (widget.session != null)
              IconButton(
                key: const Key('alternate-native-entry'),
                tooltip: _alternateNativePlacement == null ? '原生广告' : '第二原生广告',
                icon: const Icon(Icons.view_sidebar_outlined),
                onPressed: ready && !busy ? showAlternateNativeAd : null,
              ),
            IconButton(
              tooltip: '诊断工具',
              icon: const Icon(Icons.settings),
              onPressed: busy ? null : showDiagnostics,
            ),
          ],
        ),
        bottomNavigationBar: widget.session == null
            ? null
            : NavigationBar(
                selectedIndex: _tab,
                onDestinationSelected: (value) => setState(() => _tab = value),
                destinations: const [
                  NavigationDestination(
                      icon: Icon(Icons.videocam_outlined), label: '设备'),
                  NavigationDestination(
                      icon: Icon(Icons.ad_units), label: '广告演示'),
                ],
              ),
        body: widget.session != null && _tab == 0
            ? DeviceListPage(
                key: _devicePageKey,
                session: widget.session!,
                api: widget.deviceApi,
                adsReady: ready,
                onRetryAds: initialize,
                onAuthenticationExpired: widget.onAuthenticationExpired)
            : ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  if (widget.accountLabel != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(widget.accountLabel!),
                    ),
                  const Text('Flutter / Android / iOS 共用原生广告核心'),
                  const SizedBox(height: 8),
                  if (ready && activeConfiguration != config.appConfiguration)
                    Text('当前 SDK：\n${activeConfiguration?.summary}\n\n'
                        '已保存（重启生效）：\n${config.appConfiguration.summary}')
                  else
                    Text('应用配置：\n${config.appConfiguration.summary}'),
                  const SizedBox(height: 12),
                  SelectableText(status),
                  if (hotStartReady) const Text('普通页面默认开启热启；屏蔽页面退出后自动恢复'),
                  const SizedBox(height: 20),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: consent,
                    title: const Text('同意初始化广告 SDK 并请求测试广告'),
                    onChanged: ready || busy
                        ? null
                        : (value) => setState(() => consent = value ?? false),
                  ),
                  FilledButton(
                    onPressed: !consent || ready || busy ? null : initialize,
                    child: const Text('初始化'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: ready && hotStartReady && !busy
                        ? () =>
                            Navigator.of(context).push(MaterialPageRoute<void>(
                              builder: (_) => const HotStartDemoPage(),
                            ))
                        : null,
                    child: const Text('SDK 热启动广告 Demo'),
                  ),
                  OutlinedButton(
                    onPressed: ready && !busy
                        ? () =>
                            Navigator.of(context).push(MaterialPageRoute<void>(
                              builder: (_) => const InterstitialDemoPage(),
                            ))
                        : null,
                    child: const Text('SDK 插屏广告 Demo'),
                  ),
                  OutlinedButton(
                    onPressed: _canOpenLocalDemo
                        ? () =>
                            Navigator.of(context).push(MaterialPageRoute<void>(
                              builder: (_) => const RewardVideoDemoPage(),
                            ))
                        : null,
                    child: const Text('激励视频演示'),
                  ),
                  OutlinedButton(
                    onPressed: _canOpenLocalDemo
                        ? () => _openLaunchDemo(const LaunchPlacementDemoPage(
                            mode: LaunchDemoMode.native))
                        : null,
                    child: const Text('SDK 原生全屏开屏'),
                  ),
                  OutlinedButton(
                    onPressed: _canOpenLocalDemo
                        ? () => _openLaunchDemo(const LaunchPlacementDemoPage(
                            mode: LaunchDemoMode.flutter))
                        : null,
                    child: const Text('SDK 默认 Flutter 启动页'),
                  ),
                  OutlinedButton(
                    onPressed: _canOpenLocalDemo ? customLaunch : null,
                    child: const Text('自定义布局（需支持嵌入式开屏）'),
                  ),
                  OutlinedButton(
                    onPressed:
                        _canOpenLocalDemo && _mixedSplashPlacementId.isNotEmpty
                            ? showMixedSplash
                            : null,
                    child: const Text('开屏自渲染'),
                  ),
                  if (!_localAdsEnabled)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('请在诊断工具中开启本地配置，即可使用激励视频和开屏演示。'),
                    ),
                  const SizedBox(height: 24),
                ],
              ),
      );
}

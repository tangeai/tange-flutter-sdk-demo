import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:tange_ads/tange_ads.dart';

import '../ad_demo.dart';
import '../app_configuration.dart';
import 'ad_initialization.dart';
import 'auth_api.dart';
import 'configuration_restart_page.dart';
import 'device_api.dart';
import 'demo_lifecycle_log.dart';
import 'demo_routes.dart';
import 'demo_push.dart';
import 'launch_branding.dart';
import 'login_credentials.dart';
import 'login_account_store.dart';
import 'login_page.dart';
import 'session_store.dart';

class DemoHostApp extends StatelessWidget {
  const DemoHostApp(
      {super.key,
      this.api,
      this.deviceApi,
      this.store,
      this.minimumLaunchDuration = const Duration(milliseconds: 700)});
  final IcamAuthApi? api;
  final DemoDeviceApi? deviceApi;
  final HostSessionStore? store;
  final Duration minimumLaunchDuration;

  @override
  Widget build(BuildContext context) => DemoLifecycleLog(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          navigatorObservers: [demoRouteObserver],
          title: 'Tange Ads Demo',
          theme: ThemeData(
            colorScheme:
                ColorScheme.fromSeed(seedColor: const Color(0xFF2F6BFF)),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: Colors.white,
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          home: _HostGate(
              api: api ?? IcamAuthApi(),
              deviceApi: deviceApi,
              store: store ?? HostSessionStore(),
              minimumLaunchDuration: minimumLaunchDuration),
        ),
      );
}

class _HostGate extends StatefulWidget {
  const _HostGate(
      {required this.api,
      this.deviceApi,
      required this.store,
      required this.minimumLaunchDuration});
  final IcamAuthApi api;
  final DemoDeviceApi? deviceApi;
  final HostSessionStore store;
  final Duration minimumLaunchDuration;
  @override
  State<_HostGate> createState() => _HostGateState();
}

class _HostGateState extends State<_HostGate> {
  late final DemoPush _push;
  var _ads = DemoAdInitialization();
  Object? _adStartupError;
  DemoAppConfiguration? _configuration;
  HostSession? _session;
  bool _loading = true;
  bool _launchImageRequested = false;
  bool _consent = false;
  bool _promptOpen = false;
  bool _autoLoggedIn = false;
  int _restoreGeneration = 0;
  int _sessionRevision = 0;
  Future<void>? _signOutFuture;
  bool _logoutPromptOpen = false;
  bool _cleanupRequired = false;
  bool _configurationRestartRequired = false;
  String? _startupError;
  String? _loginError;
  String _savedUsername = '';
  String _savedAreaCode = '86';

  @override
  void initState() {
    super.initState();
    _push = DemoPush(widget.api);
    _restore();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final binding = WidgetsBinding.instance;
    if (defaultTargetPlatform == TargetPlatform.iOS &&
        !_launchImageRequested &&
        !binding.firstFrameRasterized) {
      _launchImageRequested = true;
      // Keep the native launch image visible while Flutter decodes its copy.
      binding.deferFirstFrame();
      unawaited(precacheImage(
              const AssetImage(AppLaunchBranding.backgroundAsset), context)
          .whenComplete(binding.allowFirstFrame));
    }
  }

  @override
  void dispose() {
    _push.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    final generation = ++_restoreGeneration;
    final minimum = Future<void>.delayed(widget.minimumLaunchDuration);
    try {
      var configuration = await DemoAppConfigurationStore.load();
      final consent = await widget.store.hasConsent();
      if (consent) {
        await _startLogCollection();
        final endpoints = await TangeAds.getCachedServices(TangeServiceOptions(
            appId: configuration.appId,
            packageName: configuration.packageName,
            environment: configuration.serviceEnvironment));
        configuration = configuration.withOpenApiHost(endpoints.openApiHost);
        await TangeLog.write('EP snapshot source=${endpoints.source}',
            source: 'FlutterDemo/Startup');
      }
      if (!mounted || generation != _restoreGeneration) return;
      _configuration = configuration;
      _consent = consent;
      if (consent) unawaited(_refreshEndpoints(configuration, generation));
      HostSession? session;
      SavedHostLogin? saved;
      RememberedLoginAccount? account;
      String? loginError;
      if (consent) {
        saved = await widget.store.read();
        if (saved != null && saved.session.configuration != configuration) {
          await widget.store.clear();
          saved = null;
        }
        account = await LoginAccountStore.read(configuration);
        // Upgrade an existing successful login before its session is cleared.
        // This copies only the account and area code, never its credentials.
        if (account == null && saved?.credentials != null) {
          account = RememberedLoginAccount(
              username: saved!.credentials!.username,
              areaCode: saved.credentials!.areaCode);
          await _rememberAccount(configuration, account);
        }
      } else {
        // iOS Keychain can survive app removal. A fresh install must require
        // consent and login again, even if an older Keychain entry survives.
        await widget.store.clear();
      }
      if (saved != null) {
        try {
          await TangeLog.write('restore_validation_started',
              source: 'FlutterDemo/Session');
          session = await widget.api
              .authenticate(saved.session.withConfiguration(configuration));
        } on HostSessionExpired {
          if (!mounted || generation != _restoreGeneration) return;
          _cleanupRequired = true;
          await _clearSessionData();
          _cleanupRequired = false;
          saved = null;
          session = null;
          loginError = '登录已失效，请重新登录';
          await TangeLog.write(
              'restore_validation_expired session_cleared=true',
              source: 'FlutterDemo/Session');
        } on HostAuthException catch (error) {
          if (!mounted || generation != _restoreGeneration) return;
          loginError = error.message;
          await _ads.updateIdentity(userId: 0, token: '');
          final reason =
              error is HostSessionValidationTimeout ? 'timeout' : 'unavailable';
          await TangeLog.write(
              'restore_validation_$reason session_retained=true',
              source: 'FlutterDemo/Session');
        }
        if (session != null) {
          if (!mounted || generation != _restoreGeneration) return;
          await TangeLog.write('restore_validation_succeeded',
              source: 'FlutterDemo/Session');
          await _ads.updateIdentity(
              userId: int.parse(session.userId), token: session.token);
        }
      } else {
        if (consent) {
          // Native iOS permits omitted tokens to reuse its current identity.
          // Explicitly clear it before a guest attempt, including config changes.
          await _ads.updateIdentity(userId: 0, token: '');
        }
        await minimum;
      }
      if (!mounted || generation != _restoreGeneration) return;
      configuration =
          _configuration!; // Retain an EP update completed during validation.
      session = session?.withConfiguration(configuration);
      await minimum;
      if (!mounted || generation != _restoreGeneration) return;
      setState(() {
        _configuration = configuration;
        _consent = consent;
        _session = session;
        _sessionRevision++;
        _autoLoggedIn = session != null;
        _loginError = loginError;
        _adStartupError = null;
        _savedUsername = account?.username ?? '';
        _savedAreaCode = account?.areaCode ?? '86';
        _loading = false;
        _startupError = null;
      });
      if (consent) {
        // EP refresh and cached ad initialization run independently of the page.
        _push.setSession(session);
        // Native initialize joins this EP refresh before fetching fresh config.
        unawaited(_ads
            .initialize(configuration,
                userId: session == null ? 0 : int.parse(session.userId),
                token: session?.token ?? '')
            .catchError((Object error) {
          if (!mounted || generation != _restoreGeneration) return;
          unawaited(TangeLog.write('Startup advertising unavailable',
              source: 'FlutterDemo/Startup'));
        }));
      }
      if (!consent) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _offerConsent());
      }
    } on Object catch (error) {
      if (mounted && generation == _restoreGeneration) {
        setState(() => _startupError = _cleanupRequired
            ? '登录状态清理未完成，请重试'
            : error is HostAuthException
                ? error.message
                : '启动准备失败，请解锁设备后重试');
        unawaited(TangeLog.write(
            'restore_validation_blocked token_retained=${!_cleanupRequired}',
            source: 'FlutterDemo/Session'));
      }
    }
  }

  Future<void> _refreshEndpoints(
      DemoAppConfiguration configuration, int generation) async {
    try {
      final endpoints = await TangeAds.prepareServices(TangeServiceOptions(
          appId: configuration.appId,
          packageName: configuration.packageName,
          environment: configuration.serviceEnvironment));
      if (!mounted ||
          generation != _restoreGeneration ||
          _configuration != configuration) {
        return;
      }
      final updated = configuration.withOpenApiHost(endpoints.openApiHost);
      setState(() {
        _configuration = updated;
        _session = _session?.withConfiguration(updated);
      });
      unawaited(TangeLog.write('EP refreshed source=${endpoints.source}',
          source: 'FlutterDemo/Startup'));
    } on Object {
      unawaited(TangeLog.write('EP refresh failed; cached endpoint retained',
          source: 'FlutterDemo/Startup'));
    }
  }

  Future<void> _offerConsent() async {
    if (!mounted || _promptOpen || _consent || _configuration == null) return;
    _promptOpen = true;
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('用户协议与隐私政策'),
          content: SingleChildScrollView(
              child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('欢迎使用 iCam365 广告演示应用。\n\n'
                  '为提供账号登录和广告演示服务，我们会处理你主动填写的账号信息，并在你同意后按需初始化广告 SDK。\n\n'
                  '请阅读以下协议，了解个人信息的处理方式。未同意前，不会登录、初始化广告 SDK 或请求广告。'),
              const SizedBox(height: 12),
              TextButton(
                  onPressed: () => openHostAgreement(
                      dialogContext, widget.api, _configuration!,
                      privacy: false),
                  child: const Text('阅读《用户协议》')),
              TextButton(
                  onPressed: () => openHostAgreement(
                      dialogContext, widget.api, _configuration!,
                      privacy: true),
                  child: const Text('阅读《隐私政策》')),
            ],
          )),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('不同意')),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('同意并继续')),
          ],
        ),
      ),
    );
    try {
      if (accepted == true) {
        await widget.store.acceptConsent();
        if (mounted) {
          setState(() {
            _consent = true;
            _loading = true;
          });
        }
        await _restore();
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('协议确认未能保存，请重试')));
      }
    } finally {
      _promptOpen = false;
    }
  }

  Future<void> _saveAndSync(
      HostSession session, HostLoginCredentials? credentials) async {
    await widget.store.save(session, credentials: credentials);
    await _ads.updateIdentity(
        userId: int.parse(session.userId), token: session.token);
  }

  Future<void> _rememberAccount(DemoAppConfiguration configuration,
      RememberedLoginAccount account) async {
    try {
      await LoginAccountStore.save(configuration, account);
    } on Object {
      // The optional form hint must not undo a successful authenticated session.
      // Its in-memory copy can still fill the form after logout in this process.
      unawaited(TangeLog.write('login_account_cache_write_failed',
          source: 'FlutterDemo/Session'));
    }
  }

  Future<void> _startLogCollection() async {
    try {
      await TangeLog.startCollection();
      await TangeLog.write('Host consent accepted; log collection started',
          source: 'FlutterDemo');
    } on Object {
      // Diagnostics storage availability must not prevent login or advertising.
    }
  }

  Future<void> _authenticated(
      HostSession session, HostLoginCredentials? credentials) async {
    if (!_consent || session.configuration != _configuration) {
      throw const HostAuthException('应用配置已变化，请重新登录');
    }
    final generation = _restoreGeneration;
    if (credentials != null) {
      // QR login has already authenticated; password login validates its token too.
      session = await widget.api
          .authenticate(session.withConfiguration(_configuration!));
    }
    if (!mounted ||
        generation != _restoreGeneration ||
        _signOutFuture != null) {
      throw const HostAuthException('登录状态已变化，请重试');
    }
    session = session.withConfiguration(_configuration!);
    await _saveAndSync(session, credentials);
    if (!mounted) return;
    if (generation != _restoreGeneration ||
        !_consent ||
        session.configuration != _configuration) {
      throw const HostAuthException('应用配置已变化，请重新登录');
    }
    // EP may have completed while identity synchronization waited for startup.
    session = session.withConfiguration(_configuration!);
    if (credentials != null) {
      await _rememberAccount(
          session.configuration,
          RememberedLoginAccount(
              username: credentials.username, areaCode: credentials.areaCode));
    }
    if (!mounted || generation != _restoreGeneration) return;
    setState(() {
      _session = session;
      _sessionRevision++;
      _adStartupError = null;
      _autoLoggedIn = false;
      _loginError = null;
      if (credentials != null) {
        _savedUsername = credentials.username;
        _savedAreaCode = credentials.areaCode;
      }
    });
    _push.setSession(session);
  }

  Future<void> _clearSessionData() async {
    _push.setSession(null);
    // Attempt every cleanup even if another operation fails. Keep admission
    // blocked until persistent state and SDK identity have both been cleared.
    await Future.wait([
      widget.store.clear(),
      TangeAds.setHotStartAllowed(false),
      TangeAds.disableHotStart(),
      _ads.updateIdentity(userId: 0, token: ''),
    ]);
  }

  Future<void> _expireSession(int revision) async {
    if (!mounted || revision != _sessionRevision || _session == null) return;
    await _signOut(error: '登录已失效，请重新登录');
  }

  Future<void> _confirmSignOut(int revision) async {
    if (!mounted ||
        revision != _sessionRevision ||
        _session == null ||
        _signOutFuture != null ||
        _logoutPromptOpen) {
      return;
    }
    _logoutPromptOpen = true;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('退出登录'),
          content: const Text('确定要退出当前账号吗？退出后需要重新登录。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('确认退出'),
            ),
          ],
        ),
      );
      // Expiry or an environment change can invalidate the dialog's session.
      if (confirmed == true &&
          mounted &&
          revision == _sessionRevision &&
          _session != null) {
        await _signOut();
      }
    } finally {
      _logoutPromptOpen = false;
    }
  }

  Future<void> _signOut({String? error}) => _signOutFuture ??=
      _performSignOut(error: error).whenComplete(() => _signOutFuture = null);

  Future<void> _performSignOut({String? error}) async {
    ++_restoreGeneration;
    ++_sessionRevision;
    _cleanupRequired = true;
    // Close all host business pages immediately, before asynchronous cleanup.
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      _session = null;
      _loading = true;
      _autoLoggedIn = false;
      _startupError = null;
      _loginError = error;
    });
    try {
      await _clearSessionData();
      _cleanupRequired = false;
      await TangeLog.write(
          'session_cleared reason=${error == null ? "logout" : "authentication_expired"}',
          source: 'FlutterDemo/Session');
      if (!mounted) return;
      setState(() => _loading = false);
    } on Object {
      if (mounted) setState(() => _startupError = '登录状态清理未完成，请重试');
    }
  }

  Future<void> _configure() async {
    final value = await Navigator.of(context)
        .push<DemoAppConfiguration>(MaterialPageRoute(
      builder: (_) =>
          DemoAppConfigurationPage(initialConfiguration: _configuration!),
    ));
    if (!mounted || value == null) return;
    if (value != _configuration) {
      await _restartForConfiguration(value);
    }
  }

  Future<void> _restartForConfiguration(DemoAppConfiguration value) async {
    if (!mounted || value == _configuration || _configurationRestartRequired) {
      return;
    }
    ++_restoreGeneration;
    ++_sessionRevision;
    _push.setSession(null);
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      _configurationRestartRequired = true;
      _configuration = value;
      _session = null;
      _autoLoggedIn = false;
      _savedUsername = '';
      _savedAreaCode = '86';
    });
  }

  Future<void> _recover() async {
    try {
      if (!mounted) return;
      setState(() {
        _startupError = null;
        _loading = true;
      });
      if (_cleanupRequired) {
        await _signOut(error: _loginError ?? '登录已失效，请重新登录');
      } else {
        await _restore();
      }
    } on Object {
      if (mounted) setState(() => _startupError = '无法访问登录状态，请解锁设备后重试');
    }
  }

  Future<void> _reloadConfiguration() async {
    if (!mounted) return;
    setState(() {
      _ads = DemoAdInitialization();
      _configurationRestartRequired = false;
      _cleanupRequired = false;
      _startupError = null;
      _loginError = null;
      _adStartupError = null;
      _loading = true;
    });
    await _restore();
  }

  @override
  Widget build(BuildContext context) {
    if (_configurationRestartRequired) {
      return ConfigurationRestartPage(
          prepare: _clearSessionData, reload: _reloadConfiguration);
    }
    if (_loading || _startupError != null) {
      return HostLaunchPage(error: _startupError, onRetry: _recover);
    }
    final session = _session;
    final revision = _sessionRevision;
    if (session == null) {
      return HostLoginPage(
        configuration: _configuration!,
        api: widget.api,
        privacyAccepted: _consent,
        onConsent: _offerConsent,
        onAuthenticated: _authenticated,
        onConfigure: _configure,
        initialError: _loginError,
        initialUsername: _savedUsername,
        initialAreaCode: _savedAreaCode,
      );
    }
    return ColdStartDemo(
      initializeAds: (configuration, retry) => _ads.initialize(configuration,
          userId: int.parse(session.userId),
          token: session.token,
          retry: retry),
      initialInitializationError: _adStartupError,
      session: session,
      deviceApi: widget.deviceApi,
      key: ValueKey(
          '${session.configuration.environment.name}:${session.userId}:$revision'),
      config: ColdStartDemoConfig(
        enabled: _autoLoggedIn &&
            const bool.fromEnvironment('TANGE_AD_COLD_START',
                defaultValue: true),
        consentAccepted: _consent,
        userId: int.parse(session.userId),
        token: session.token,
      ).withAppConfiguration(_configuration!),
      accountLabel: session.nickname.isEmpty
          ? '已登录 · ID ${session.userId}'
          : session.nickname,
      onLogout: () => _confirmSignOut(revision),
      onAuthenticationExpired: () => _expireSession(revision),
      onConfigurationChanged: _restartForConfiguration,
    );
  }
}

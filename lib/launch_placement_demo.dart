import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tange_ads/tange_ads.dart';

import 'app/launch_branding.dart';
import 'app/local_demo_ads.dart';

enum LaunchDemoMode {
  native('SDK 原生全屏开屏'),
  flutter('SDK 默认 Flutter 启动页');

  const LaunchDemoMode(this.title);
  final String title;
  String get defaultPlacement => switch (this) {
        native => LocalDemoAds.nativePlacement,
        flutter => LocalDemoAds.flutterPlacement,
      };
}

/// Host configuration only. No SDK view or request exists until confirmation.
class LaunchPlacementDemoPage extends StatefulWidget {
  const LaunchPlacementDemoPage({super.key, required this.mode});
  final LaunchDemoMode mode;

  @override
  State<LaunchPlacementDemoPage> createState() =>
      _LaunchPlacementDemoPageState();
}

class _LaunchPlacementDemoPageState extends State<LaunchPlacementDemoPage> {
  static int _sequence = 0;
  late final _placement =
      TextEditingController(text: widget.mode.defaultPlacement);
  bool _showing = false;
  String? _nativeSession;
  String? _result;

  Future<void> _show() async {
    if (_showing) return;
    FocusScope.of(context).unfocus();
    final options = TangeLaunchOptions(
        placementId: LocalDemoAds.resolvePlacement(_placement.text));
    setState(() => _showing = true);
    try {
      if (!await LocalDemoAds.isEnabled()) {
        if (mounted) setState(() => _result = '请先在诊断工具中开启本地配置。');
        return;
      }
      if (!mounted) return;
      TangeLaunchResult? result;
      if (widget.mode == LaunchDemoMode.native) {
        _nativeSession = 'demo_native_launch_${++_sequence}';
        result =
            await showBrandedFullscreen(options, sessionId: _nativeSession);
      } else {
        result = await showBrandedLaunchPage(context, options);
      }
      if (mounted) {
        setState(() => _result = result == null
            ? '已返回，可继续修改广告位 ID。'
            : '本次展示结果：${result.reason}'
                '${result.message == null ? '' : '\n${result.message}'}');
      }
    } on Object {
      if (mounted) setState(() => _result = '广告展示失败，可调整广告位 ID 后重试。');
    } finally {
      _nativeSession = null;
      if (mounted) setState(() => _showing = false);
    }
  }

  @override
  void dispose() {
    _placement.dispose();
    final session = _nativeSession;
    if (session != null) {
      unawaited(TangeAds.cancelLaunch(session).catchError((Object _) {}));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.mode.title)),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          const Text('填写开屏广告位 ID，确定后再加载广告。展示结束后可继续修改。'),
          const SizedBox(height: 24),
          TextField(
            key: const Key('launch-demo-placement'),
            controller: _placement,
            enabled: !_showing,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: '开屏广告位 ID（业务 adId）',
              helperText: '留空使用默认广告位 ${LocalDemoAds.fallbackPlacement}',
              helperMaxLines: 2,
              border: const OutlineInputBorder(),
            ),
          ),
          if (_result != null)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(_result!, key: const Key('launch-demo-result')),
            ),
        ]),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            key: const Key('launch-demo-confirm'),
            onPressed: _showing ? null : _show,
            child: Text(_showing ? '正在展示…' : '确定并展示广告'),
          ),
        ),
      );
}

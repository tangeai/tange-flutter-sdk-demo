import 'dart:async';
import 'package:flutter/material.dart';
import 'package:tange_ads/tange_ads.dart';

class InterstitialDemoPage extends StatefulWidget {
  const InterstitialDemoPage({super.key});
  @override
  State<InterstitialDemoPage> createState() => _InterstitialDemoPageState();
}

class _InterstitialDemoPageState extends State<InterstitialDemoPage> {
  final _placement = TextEditingController(
      text: const String.fromEnvironment('TANGE_INTERSTITIAL_AD_ID',
          defaultValue: 'YOUR_INTERSTITIAL_ID'));
  final _events = <String>[];
  TangeInterstitialController? _controller;
  bool _autoShow = true;
  bool _displayPending = false;

  void _log(String message) {
    unawaited(TangeLog.write(message, source: 'FlutterDemo/Interstitial'));
    if (!mounted) return;
    setState(() {
      _events.insert(0, message);
      if (_events.length > 30) _events.removeLast();
    });
  }

  Future<void> _load(bool autoShow) async {
    TangeInterstitialController? request;
    try {
      request = _controller ??=
          TangeAds.createInterstitial(placementId: _placement.text);
      if (autoShow) _displayPending = true;
      _log(autoShow ? '加载后展示：复用缓存或等待在途请求' : '只预加载，不展示');
      final result = autoShow
          ? await TangeAds.showInterstitial(request)
          : await TangeAds.loadInterstitial(request);
      if (!mounted || !identical(_controller, request)) return;
      if (autoShow && identical(_controller, request)) _displayPending = false;
      _log('${result.reason} · 已曝光=${result.shown} ${result.message ?? ''}');
    } on Object catch (error) {
      if (autoShow && identical(_controller, request)) _displayPending = false;
      _log('操作失败：$error');
    }
  }

  Future<void> _release() async {
    final old = _controller;
    _controller = null;
    if (old != null) await TangeAds.releaseInterstitial(old);
    if (_controller == null) _displayPending = false;
    _log('已释放，可修改广告 ID');
  }

  Future<void> _preview() async {
    if (_placement.text.trim().isEmpty) {
      _log('请先填写插屏业务广告 ID');
      return;
    }
    // Pure preload can continue while this route is covered. No late auto-show
    // request is left pending when navigating to the simulated camera page.
    unawaited(_load(false));
    if (!mounted) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('设备预览示例')),
        body:
            const Center(child: Text('返回设备列表时，调用 TangeAds.showInterstitial。')),
      ),
    ));
    if (mounted) await _load(true);
  }

  @override
  void dispose() {
    final controller = _controller;
    if (controller != null) {
      unawaited(
          TangeAds.releaseInterstitial(controller).catchError((Object _) {}));
    }
    _placement.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('SDK 插屏广告 Demo')),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          const Text('无需广告容器。SDK 处理缓存复用、等待超时和加载成功后展示。请先在首页完成初始化。'),
          const SizedBox(height: 16),
          TextField(
            controller: _placement,
            enabled: _controller == null,
            decoration: const InputDecoration(
                labelText: '插屏广告 ID（服务端 adId）',
                helperText: '也可通过 TANGE_INTERSTITIAL_AD_ID 配置'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('加载成功后立即展示'),
            subtitle: Text(_autoShow
                ? 'TangeAds.showInterstitial'
                : 'TangeAds.loadInterstitial：只预加载'),
            value: _autoShow,
            onChanged: (value) => setState(() => _autoShow = value),
          ),
          FilledButton(
              onPressed: () => _load(_autoShow), child: const Text('执行加载')),
          OutlinedButton(
              onPressed: _displayPending ? null : _preview,
              child: const Text('预加载 → 模拟设备预览 → 返回自动展示')),
          OutlinedButton(
              onPressed: () async {
                await _controller?.cancel();
                _log('已取消本次请求');
              },
              child: const Text('取消等待')),
          OutlinedButton(onPressed: _release, child: const Text('释放并修改广告 ID')),
          const SizedBox(height: 16),
          const Text('在预加载中打开开关并再次加载，会升级为自动展示；重复调用不会重复请求或展示。退出本页会释放会话。'),
          const SizedBox(height: 16),
          SelectableText(_events.join('\n')),
        ]),
      );
}

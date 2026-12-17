import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tange_ads/tange_ads.dart';

class RewardVideoDemoPage extends StatefulWidget {
  const RewardVideoDemoPage({super.key});

  @override
  State<RewardVideoDemoPage> createState() => _RewardVideoDemoPageState();
}

class _RewardVideoDemoPageState extends State<RewardVideoDemoPage> {
  final _placement = TextEditingController(
    text: defaultTargetPlatform == TargetPlatform.iOS
        ? 'YOUR_IOS_REWARDED_ID'
        : 'YOUR_ANDROID_REWARDED_ID',
  );
  TangeRewardVideoController? _session;
  bool get _supportsShow =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);
  bool _ready = false;
  bool _busy = false;
  String _loadStatus = '';
  String _showStatus = '';
  String _rewardStatus = '';
  Map<Object?, Object?>? _impression;
  static const _impressionLabels = {
    'networkName': '广告渠道',
    'networkFirmId': '渠道 ID',
    'adSourceId': '广告源 ID',
    'topOnPlacementId': '聚合广告位 ID',
    'showId': '展示 ID',
  };

  String _impressionValue(String field) {
    final value = _impression?[field];
    if (value is num) return value.toString();
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return '未提供';
  }

  Future<void> _load() async {
    final id = _placement.text.trim();
    if (_busy || id.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _ready = false;
      _loadStatus = '正在加载激励视频…';
      _showStatus = '';
      _impression = null;
      _rewardStatus = '';
    });
    final previous = _session;
    final session = TangeAds.createRewardVideo(id);
    _session = session;
    String status;
    try {
      if (previous != null) await TangeAds.cancelRewardVideo(previous);
      if (!mounted || _session != session) return;
      final result = await TangeAds.loadRewardVideo(session);
      if (!mounted || _session != session) return;
      _ready = result.isReady;
      status = switch (result.reason) {
        'ready' => '激励视频加载成功',
        'ad_unavailable' => '广告位不可用，请检查业务广告位 ID、广告类型和配置开关。',
        'sdk_not_initialized' => '请先初始化广告 SDK。',
        'load_timeout' => '激励视频加载超时，可以重试。',
        'cancelled' => '加载已取消',
        _ => ['激励视频加载失败', result.errorCode, result.message]
            .whereType<String>()
            .where((part) => part.isNotEmpty)
            .join(' '),
      };
    } on MissingPluginException {
      status = '当前 SDK 版本尚不支持激励视频加载。';
    } on PlatformException catch (error) {
      status = '激励视频加载失败：${error.message ?? error.code}';
    }
    if (!mounted || _session != session) return;
    if (!_ready) _cancel();
    setState(() {
      _busy = false;
      _loadStatus = status;
      _rewardStatus = _ready ? '等待播放' : '未收到奖励回调';
    });
  }

  Future<void> _show() async {
    final session = _session;
    if (_busy ||
        !_ready ||
        session == null ||
        session.placementId != _placement.text.trim()) {
      return;
    }
    setState(() {
      _ready = false;
      _busy = true;
      _showStatus = '正在展示激励视频…';
      _rewardStatus = '等待奖励回调';
    });
    String status;
    Map<Object?, Object?>? impression;
    var rewarded = false;
    try {
      final result = await TangeAds.showRewardVideo(session, onReward: () {
        if (!mounted || _session != session || rewarded) return;
        rewarded = true;
        setState(() => _rewardStatus = '已收到奖励回调');
      });
      impression = result.impression;
      status = switch (result.reason) {
        'closed' => '视频已关闭',
        'cache_not_ready' => '激励视频缓存已失效，请重新加载。',
        'host_blocked' || 'busy' => '当前无法展示，请返回前台后重试。',
        'show_timeout' => '激励视频展示超时，请重新加载。',
        'cancelled' => '展示已取消',
        _ => '激励视频展示失败：${result.message ?? result.reason}',
      };
    } on MissingPluginException {
      status = '当前 SDK 版本尚不支持激励视频展示。';
    } on PlatformException catch (error) {
      status = '激励视频展示失败：${error.message ?? error.code}';
    }
    if (!mounted || _session != session) return;
    _cancel();
    setState(() {
      _busy = false;
      _showStatus = status;
      _impression = impression;
      _rewardStatus = rewarded ? '已收到奖励回调' : '未收到奖励回调';
    });
  }

  void _cancel() {
    final session = _session;
    _session = null;
    _ready = false;
    if (session != null) {
      unawaited(TangeAds.cancelRewardVideo(session).catchError((Object _) {}));
    }
  }

  @override
  void dispose() {
    _cancel();
    _placement.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('激励视频介绍')),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(_supportsShow
                ? '加载成功后可播放激励视频，关闭后可查看奖励结果。'
                : '激励视频可用于观看广告后领取奖励。本页可测试当前业务广告位的加载结果。'),
            const SizedBox(height: 20),
            TextField(
              controller: _placement,
              enabled: !_busy,
              autocorrect: false,
              decoration: const InputDecoration(labelText: '业务广告位 ID'),
              onChanged: (_) => setState(() {
                _cancel();
                _impression = null;
                _loadStatus = '';
                _showStatus = '';
                _rewardStatus = '';
              }),
              onSubmitted: (_) => _load(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed:
                  !_busy && _placement.text.trim().isNotEmpty ? _load : null,
              child: const Text('加载激励视频'),
            ),
            if (_supportsShow)
              OutlinedButton(
                onPressed: !_busy && _ready ? _show : null,
                child: const Text('展示激励视频'),
              ),
            if (_loadStatus.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final status in [_loadStatus, _showStatus, _rewardStatus])
                if (status.isNotEmpty)
                  Semantics(liveRegion: true, child: Text(status)),
            ],
            if (_impression != null) ...[
              const SizedBox(height: 16),
              Text('本次激励视频曝光信息',
                  style: Theme.of(context).textTheme.titleMedium),
              for (final field in _impressionLabels.entries)
                Text('${field.value}：${_impressionValue(field.key)}'),
            ],
          ],
        ),
      );
}

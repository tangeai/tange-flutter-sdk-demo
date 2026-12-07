import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:tange_ads/tange_ads.dart';

import 'app/launch_branding.dart';
import 'app/local_demo_ads.dart';

enum LaunchBackground {
  branded('品牌背景', AppLaunchBranding.backgroundColor),
  white('纯白', Colors.white),
  mint('薄荷绿', Color(0xFFE8F5E9)),
  dark('深色', Color(0xFF202632));

  const LaunchBackground(this.label, this.color);
  final String label;
  final Color color;
}

@immutable
class CustomLaunchConfiguration {
  const CustomLaunchConfiguration({
    required this.placementId,
    this.brandTitle = AppLaunchBranding.title,
    this.showBrandRegion = true,
    this.showLogo = true,
    this.background = LaunchBackground.branded,
    this.brandAtTop = false,
    this.brandHeight = 96,
    this.adPadding = 0,
  });

  final String placementId;
  final String brandTitle;
  final bool showBrandRegion;
  final bool showLogo;
  final LaunchBackground background;
  final bool brandAtTop;
  final double brandHeight;
  final double adPadding;
}

/// Editing this page never mounts an SDK ad view or starts an ad request.
class CustomLaunchDemoPage extends StatefulWidget {
  const CustomLaunchDemoPage({super.key});

  @override
  State<CustomLaunchDemoPage> createState() => _CustomLaunchDemoPageState();
}

class _CustomLaunchDemoPageState extends State<CustomLaunchDemoPage> {
  final _placement = TextEditingController(text: LocalDemoAds.customPlacement);
  final _title = TextEditingController(text: AppLaunchBranding.title);
  LaunchBackground _background = LaunchBackground.branded;
  bool _showBrandRegion = true,
      _showLogo = true,
      _brandAtTop = false,
      _opening = false;
  double _brandHeight = 96, _adPadding = 0;
  String? _result;

  // Leave a small margin above the channel's observed 80% screen-area floor.
  double get _adArea =>
      MediaQuery.sizeOf(context).width *
      MediaQuery.sizeOf(context).height *
      .81;
  Size get _available => Size(
      MediaQuery.sizeOf(context).width -
          MediaQuery.viewPaddingOf(context).horizontal,
      MediaQuery.sizeOf(context).height -
          MediaQuery.viewPaddingOf(context).vertical);
  double get _maxPadding {
    final width = _available.width,
        height = _available.height - (_showBrandRegion ? 64 : 0);
    return ((width +
                height -
                math.sqrt(math.pow(width - height, 2) + 4 * _adArea)) /
            4)
        .clamp(0.0, 24.0);
  }

  double get _padding => _adPadding.clamp(0.0, _maxPadding);
  double get _maxBrandHeight => (_available.height -
          2 * _padding -
          _adArea / (_available.width - 2 * _padding))
      .clamp(0.0, 180.0);
  double get _minBrandHeight => math.min(64, _maxBrandHeight);

  CustomLaunchConfiguration get _configuration => CustomLaunchConfiguration(
        placementId: LocalDemoAds.resolvePlacement(_placement.text),
        brandTitle: _title.text.trim(),
        showBrandRegion: _showBrandRegion,
        showLogo: _showLogo,
        background: _background,
        brandAtTop: _brandAtTop,
        brandHeight: _brandHeight.clamp(_minBrandHeight, _maxBrandHeight),
        adPadding: _padding,
      );

  Future<void> _showAd() async {
    if (_opening) return;
    FocusScope.of(context).unfocus();
    final configuration = _configuration;
    setState(() => _opening = true);
    try {
      final embeddedSupported = await TangeAds.supportsEmbeddedSplash();
      if (!mounted) return;
      final result = await Navigator.of(context).push<TangeLaunchResult>(
        MaterialPageRoute(
          builder: (_) => CustomLaunchPreviewPage(
            configuration: configuration,
            embeddedSupported: embeddedSupported,
          ),
        ),
      );
      if (mounted) {
        setState(() => _result = result == null
            ? '已返回，可继续调整配置。'
            : '本次展示结果：${result.reason}'
                '${result.message == null ? '' : '\n${result.message}'}');
      }
    } on Object {
      if (mounted) setState(() => _result = '无法打开广告预览，请稍后重试。');
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  void dispose() {
    _placement.dispose();
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('自定义开屏配置')),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            key: const Key('custom-launch-confirm'),
            onPressed: _opening ? null : _showAd,
            child: Text(_opening ? '正在展示…' : '确定并展示广告'),
          ),
        ),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          const Text('先调整布局，确定后再加载广告。返回此页可继续修改。'),
          const SizedBox(height: 8),
          const Text('广告区域至少保留屏幕的 80%；品牌区和边距的可调范围会随屏幕适配。'),
          const SizedBox(height: 8),
          const Text(
              'iOS 不支持嵌入式开屏容器时会自动使用原生全屏开屏；背景、品牌文字和 Logo 生效，品牌位置、高度和广告边距仅用于支持嵌入式开屏的平台。'),
          const SizedBox(height: 16),
          SizedBox(
            height: 224,
            child: Center(
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _LaunchLayout(
                    configuration: _configuration,
                    ad: const ColoredBox(
                      color: Color(0xFFE1E5ED),
                      child: Center(
                        child: Text('广告展示区域\n确认后加载',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Color(0xFF303846))),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            key: const Key('custom-launch-placement'),
            controller: _placement,
            decoration: InputDecoration(
              labelText: '开屏广告位 ID（可选）',
              helperText: '留空使用默认广告位 ${LocalDemoAds.fallbackPlacement}',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          SwitchListTile(
            key: const Key('custom-launch-show-brand'),
            contentPadding: EdgeInsets.zero,
            title: const Text('显示品牌区'),
            subtitle: const Text('关闭后隐藏品牌文字和 Logo，广告区自动扩展'),
            value: _showBrandRegion,
            onChanged: (value) => setState(() => _showBrandRegion = value),
          ),
          TextField(
            key: const Key('custom-launch-title'),
            controller: _title,
            enabled: _showBrandRegion,
            maxLength: 40,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
                labelText: '品牌文字', border: OutlineInputBorder()),
          ),
          SwitchListTile(
            key: const Key('custom-launch-show-logo'),
            contentPadding: EdgeInsets.zero,
            title: const Text('显示内置 Logo'),
            value: _showLogo,
            onChanged: _showBrandRegion
                ? (value) => setState(() => _showLogo = value)
                : null,
          ),
          DropdownButtonFormField<LaunchBackground>(
            key: const Key('custom-launch-background'),
            value: _background,
            decoration: const InputDecoration(labelText: '页面背景'),
            items: LaunchBackground.values
                .map((value) =>
                    DropdownMenuItem(value: value, child: Text(value.label)))
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => _background = value);
            },
          ),
          const SizedBox(height: 20),
          const Text('品牌区位置'),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('顶部')),
              ButtonSegment(value: false, label: Text('底部')),
            ],
            selected: {_brandAtTop},
            onSelectionChanged: _showBrandRegion
                ? (value) => setState(() => _brandAtTop = value.single)
                : null,
          ),
          const SizedBox(height: 20),
          Text('品牌区高度：${_configuration.brandHeight.round()}'),
          Slider(
            key: const Key('custom-launch-brand-height'),
            value: _configuration.brandHeight,
            min: _minBrandHeight,
            max: _maxBrandHeight,
            label: '${_configuration.brandHeight.round()}',
            onChanged: _showBrandRegion
                ? (value) => setState(() => _brandHeight = value)
                : null,
          ),
          Text('广告区边距：${_padding.round()}'),
          Slider(
            key: const Key('custom-launch-ad-padding'),
            value: _padding,
            min: 0,
            max: _maxPadding,
            label: '${_padding.round()}',
            onChanged: (value) => setState(() => _adPadding = value),
          ),
          if (_result != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_result!, key: const Key('custom-launch-result')),
            ),
        ]),
      );
}

/// Each confirmation owns a fresh, fixed layout and an SDK view session.
class CustomLaunchPreviewPage extends StatefulWidget {
  const CustomLaunchPreviewPage({
    super.key,
    required this.configuration,
    required this.embeddedSupported,
  });
  final CustomLaunchConfiguration configuration;
  final bool embeddedSupported;

  @override
  State<CustomLaunchPreviewPage> createState() =>
      _CustomLaunchPreviewPageState();
}

class _CustomLaunchPreviewPageState extends State<CustomLaunchPreviewPage> {
  static int _sequence = 0;
  final _controller = TangeLaunchController();
  String? _fullscreenSession;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_start());
    });
  }

  Future<void> _start() async {
    final configuration = widget.configuration;
    final options = TangeLaunchOptions(
        placementId: LocalDemoAds.resolvePlacement(configuration.placementId));
    final TangeLaunchResult result;
    if (widget.embeddedSupported) {
      result = await _controller.start(options);
    } else {
      _fullscreenSession = 'custom_launch_${++_sequence}';
      result = await TangeAds.showLaunch(
        options,
        // Flutter 3.27 has no Color.toARGB32 yet.
        // ignore: deprecated_member_use
        backgroundColor: configuration.background.color.value,
        sessionId: _fullscreenSession,
        brandTitle:
            configuration.showBrandRegion ? configuration.brandTitle : '',
        logoAsset: configuration.showBrandRegion && configuration.showLogo
            ? AppLaunchBranding.logoAsset
            : null,
        backgroundAsset: configuration.background == LaunchBackground.branded
            ? AppLaunchBranding.backgroundAsset
            : null,
      );
      _fullscreenSession = null;
    }
    if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop(result);
    }
  }

  @override
  void dispose() {
    final session = _fullscreenSession;
    if (session != null) {
      unawaited(TangeAds.cancelLaunch(session).catchError((Object _) {}));
    }
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: _LaunchLayout(
            configuration: widget.configuration,
            showBack: true,
            ad: widget.embeddedSupported
                ? TangeSplashView(controller: _controller)
                : const Center(child: CircularProgressIndicator()),
          ),
        ),
      );
}

class _LaunchLayout extends StatelessWidget {
  const _LaunchLayout(
      {required this.configuration, required this.ad, this.showBack = false});
  final CustomLaunchConfiguration configuration;
  final Widget ad;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final value = configuration;
    final foreground = value.background == LaunchBackground.dark
        ? Colors.white
        : const Color(0xFF202632);
    return ColoredBox(
      color: value.background.color,
      child: Stack(fit: StackFit.expand, children: [
        if (value.background == LaunchBackground.branded)
          Image.asset(AppLaunchBranding.backgroundAsset,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => const SizedBox.expand()),
        LayoutBuilder(builder: (context, constraints) {
          final brand = SizedBox(
            key: const Key('custom-launch-brand-region'),
            height: value.brandHeight.clamp(0, constraints.maxHeight * .35),
            child: ColoredBox(
              color: value.background.color,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(children: [
                  if (showBack) BackButton(color: foreground),
                  Expanded(
                      child: Center(
                          child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (value.showLogo) ...[
                        Image.asset(AppLaunchBranding.logoAsset,
                            width: 40, height: 40, excludeFromSemantics: true),
                        if (value.brandTitle.isNotEmpty)
                          const SizedBox(width: 10),
                      ],
                      if (value.brandTitle.isNotEmpty)
                        Text(value.brandTitle,
                            style: TextStyle(color: foreground, fontSize: 18)),
                    ]),
                  ))),
                ]),
              ),
            ),
          );
          return Column(children: [
            if (value.showBrandRegion && value.brandAtTop) brand,
            Expanded(
                child: Padding(
                    padding: EdgeInsets.all(value.adPadding), child: ad)),
            if (value.showBrandRegion && !value.brandAtTop) brand,
          ]);
        }),
      ]),
    );
  }
}

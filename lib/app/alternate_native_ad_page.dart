import 'package:flutter/material.dart';
import 'package:tange_ads/tange_ads.dart';
import 'native_template_editor.dart';
import 'third_native_ad_page.dart';

class AlternateNativeAdPage extends StatefulWidget {
  const AlternateNativeAdPage({super.key, this.placementId});

  /// Omitted uses the SDK's platform-specific list native placement.
  final String? placementId;

  @override
  State<AlternateNativeAdPage> createState() => _AlternateNativeAdPageState();
}

class _AlternateNativeAdPageState extends State<AlternateNativeAdPage> {
  int _refreshToken = 0;
  String _status = '正在请求原生广告';
  TangeNativeTemplateSpec _template = const TangeNativeTemplateSpec();
  final _scroll = ScrollController();

  void _apply(TangeNativeTemplateSpec template) {
    setState(() {
      _template = template;
      _status = '正在应用模板并刷新原生广告';
      _refreshToken++;
    });
    _scroll.animateTo(0,
        duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  void _onEvent(Map<String, Object?> event) {
    if (!mounted) return;
    final stage = event['stage']?.toString() ?? 'unknown';
    final reason = event['reason']?.toString() ?? '';
    setState(() => _status = reason.isEmpty ? stage : '$stage：$reason');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(widget.placementId == null ? '原生广告验证' : '第二原生广告验证')),
        body: SingleChildScrollView(
          controller: _scroll,
          key: const Key('alternate-native-scroll'),
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ListTile(
              title: const Text('第三原生广告验证'),
              subtitle: const Text('标题在上，大图在下'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) =>
                    ThirdNativeAdPage(placementId: widget.placementId),
              )),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('广告位：${widget.placementId ?? 'SDK 默认列表原生广告位'}',
                        key: const Key('alternate-native-placement')),
                    const SizedBox(height: 6),
                    Text(
                        '自渲染样式：${_template.layout == TangeNativeLayout.imageLeft ? '左图右文' : '上图下文'}'),
                    const SizedBox(height: 6),
                    Text('状态：$_status',
                        key: const Key('alternate-native-status')),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            TangeAds.showNativeAd(
              key: const Key('alternate-native-ad'),
              placementId: widget.placementId,
              style: TangeNativeAdStyle.imageLeftTitleRight,
              template: _template,
              refreshToken: _refreshToken,
              onEvent: _onEvent,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('alternate-native-refresh'),
              onPressed: () => setState(() {
                _status = '正在刷新原生广告';
                _refreshToken++;
              }),
              icon: const Icon(Icons.refresh),
              label: const Text('刷新广告'),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
                builder: (context, constraints) => NativeTemplateEditor(
                    value: _template,
                    adWidth: constraints.maxWidth,
                    onApply: _apply)),
          ]),
        ),
      );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }
}

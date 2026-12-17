import 'package:flutter/material.dart';
import 'package:tange_ads/tange_ads.dart';

class ThirdNativeAdPage extends StatefulWidget {
  const ThirdNativeAdPage({
    super.key,
    required this.placementId,
  });

  final String? placementId;

  @override
  State<ThirdNativeAdPage> createState() => _ThirdNativeAdPageState();
}

class _ThirdNativeAdPageState extends State<ThirdNativeAdPage> {
  int _refreshToken = 0;
  String _status = '正在请求原生广告';

  void _onEvent(Map<String, Object?> event) {
    final status = switch (event['stage']) {
      'failed' => '加载失败（${event['reason']}）',
      'closed' => '广告已关闭',
      'loaded' || 'shown' => '',
      _ => null,
    };
    if (status != null && status != _status) setState(() => _status = status);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFE8E8E8),
        appBar: AppBar(title: const Text('第三原生广告验证'), actions: [
          IconButton(
            tooltip: '刷新广告',
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(() {
              _status = '正在请求原生广告';
              _refreshToken++;
            }),
          ),
        ]),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (_status.isNotEmpty) Text(_status),
                TangeAds.showNativeAd(
                  placementId: widget.placementId,
                  style: TangeNativeAdStyle.titleTopImageBottom,
                  refreshToken: _refreshToken,
                  onEvent: _onEvent,
                ),
              ]),
            ),
          ),
        ),
      );
}

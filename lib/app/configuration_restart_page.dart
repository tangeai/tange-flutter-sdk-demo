import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tange_ads/tange_ads.dart';

/// Completes configuration cleanup, then restarts without a confirmation page.
/// Android restarts its process; iOS resets SDK state and reloads the host.
class ConfigurationRestartPage extends StatefulWidget {
  const ConfigurationRestartPage(
      {super.key, required this.prepare, required this.reload});

  final Future<void> Function() prepare;
  final Future<void> Function() reload;

  @override
  State<ConfigurationRestartPage> createState() =>
      _ConfigurationRestartPageState();
}

class _ConfigurationRestartPageState extends State<ConfigurationRestartPage> {
  bool _busy = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  Future<void> _restart() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await widget.prepare();
      await TangeLog.write('configuration_saved restart_required=true',
          source: 'FlutterDemo/Startup');
      if (!mounted) return;
      if (defaultTargetPlatform == TargetPlatform.android) {
        await const MethodChannel('com.tange365.icam365/demo_navigation')
            .invokeMethod<void>('restartApp');
        if (mounted) setState(() => _busy = false);
      } else {
        await TangeAds.resetForConfigurationChange();
        if (!mounted) return;
        await widget.reload();
      }
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_busy) ...[
                      const SizedBox(height: 24),
                      const CircularProgressIndicator(),
                    ],
                    if (_failed) ...[
                      const Text('配置已保存，但重启准备未完成，请重试。',
                          textAlign: TextAlign.center),
                      const SizedBox(height: 24),
                      FilledButton(
                          onPressed: _restart, child: const Text('重试')),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

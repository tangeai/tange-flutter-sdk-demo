import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:tange_ads/tange_ads.dart';

/// Diagnostic observer only. Consent, navigation and ad policy stay with the host.
class DemoLifecycleLog extends StatefulWidget {
  const DemoLifecycleLog({super.key, required this.child});
  final Widget child;

  @override
  State<DemoLifecycleLog> createState() => _DemoLifecycleLogState();
}

class _DemoLifecycleLogState extends State<DemoLifecycleLog>
    with WidgetsBindingObserver {
  AppLifecycleState? _last;
  bool _background = false;

  void _log(String message) =>
      unawaited(TangeLog.write(message, source: 'FlutterDemo/AppLifecycle'));

  @override
  void initState() {
    super.initState();
    _last = WidgetsBinding.instance.lifecycleState;
    _background = _last == AppLifecycleState.paused;
    WidgetsBinding.instance.addObserver(this);
    _log('event=app_state state=${_last?.name ?? 'unknown'}');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == _last) return;
    _log(
        'event=app_lifecycle state=${state.name} previous=${_last?.name ?? 'unknown'}');
    _last = state;
    if (state == AppLifecycleState.paused && !_background) {
      _background = true;
      _log('event=app_background');
    } else if (state == AppLifecycleState.resumed && _background) {
      _background = false;
      _log('event=app_foreground');
    }
    // inactive/hidden are recorded as-is; a focus change alone is not background.
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

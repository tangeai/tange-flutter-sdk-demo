import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tange_ads/tange_ads.dart';

/// App navigation only; foreground detection and ad lifetime remain in the SDK.
class DemoBackgroundNavigation {
  static const channel = MethodChannel('com.tange365.icam365/demo_navigation');

  static Future<void> moveToBackground() async {
    if (await channel.invokeMethod<bool>('moveToBackground') != true) {
      throw PlatformException(
          code: 'background_failed', message: '未能切到后台，请按 Home 或上滑回到桌面');
    }
  }
}

class HotStartDemoPage extends StatefulWidget {
  const HotStartDemoPage({super.key});

  @override
  State<HotStartDemoPage> createState() => _HotStartDemoPageState();
}

class _HotStartDemoPageState extends State<HotStartDemoPage> {
  final _events = <String>[];
  StreamSubscription<TangeHotStartEvent>? _subscription;
  bool _busy = false;

  bool get _canBackground =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    _subscription = TangeAds.hotStartEvents.listen(
      (event) => _log(event.toString()),
      onError: (Object error) => _log('事件读取失败：$error'),
    );
  }

  void _log(String value) {
    unawaited(TangeLog.write(value, source: 'FlutterDemo/HotStart'));
    if (!mounted) return;
    setState(() {
      _events.insert(0, value);
      if (_events.length > 30) _events.removeLast();
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on Object catch (error) {
      _log('操作失败：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _backgroundDemo() => _run(() async {
        _log('热启已开启：在后台等待至少 3 秒，再手动返回本应用查看广告。');
        if (_canBackground) {
          await DemoBackgroundNavigation.moveToBackground();
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('热启已开启。请上滑回到桌面或按 Home，等待至少 3 秒后再返回。'),
          ));
        }
      });

  Future<void> _blockedPage() => _run(() async {
        await TangeAds.setHotStartAllowed(false);
        try {
          if (!mounted) return;
          await Navigator.of(context).push<void>(MaterialPageRoute(
            builder: (_) => const HotStartBlockedPage(),
          ));
        } finally {
          // Restore even if this Demo route was popped while admission changed.
          // This does not restart observation after the App signs out.
          await TangeAds.setHotStartAllowed(true);
          _log('已退出屏蔽页面，热启已恢复；下次后台停留至少 3 秒后返回可查看广告。');
        }
      });

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('热启动广告 Demo')),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('体验热启动广告', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text('普通页面默认开启热启。应用在后台停留至少 3 秒，再回到前台，才会触发热启检查。'),
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const Key('hot-start-background'),
              onPressed: _busy ? null : _backgroundDemo,
              icon: const Icon(Icons.open_in_new),
              style: FilledButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 18)),
              label: Text(
                _canBackground
                    ? '点击切到后台\n等待至少 3 秒，再手动返回查看热启广告'
                    : '热启已默认开启，手动切到后台\n等待至少 3 秒，再返回查看热启广告',
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('hot-start-blocked-page'),
              onPressed: _busy ? null : _blockedPage,
              icon: const Icon(Icons.shield_outlined),
              style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 18)),
              label: const Text('进入不展示热启广告的页面\n查看屏蔽与退出后恢复的代码',
                  textAlign: TextAlign.center),
            ),
            const SizedBox(height: 20),
            const Text('热启监听由 App 默认开启，返回首页后仍然生效'),
            const SizedBox(height: 8),
            if (!_canBackground)
              const Text('iPhone：点击第一个按钮后，上滑回到桌面或按 Home；等待至少 3 秒，再打开本应用。'),
            const SizedBox(height: 8),
            const Text('返回时有可用广告才展示；未就绪或被服务端开关、展示间隔限制时会跳过。'
                '只有进入屏蔽页才暂停展示；退出登录时由 App 停止监听。'),
            const SizedBox(height: 24),
            Text('最近事件', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            SelectableText(_events.isEmpty ? '尚无事件' : _events.join('\n')),
          ],
        ),
      );
}

class HotStartBlockedPage extends StatelessWidget {
  const HotStartBlockedPage({super.key});

  static const exampleCode = '''// 在上一页的 State 中调用，SDK 已初始化并开启热启。
await TangeAds.setHotStartAllowed(false);
try {
  if (!mounted) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => const HotStartBlockedPage(),
    ),
  );
} finally {
  // 返回按钮、系统返回或侧滑退出后都会执行。
  // 恢复准入不会重新开启已停止的监听。
  // 退出登录时仍由 App 调用 disableHotStart()。
  await TangeAds.setHotStartAllowed(true);
}''';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('本页已屏蔽热启广告')),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Icon(Icons.shield_outlined, size: 48),
            const SizedBox(height: 16),
            Text('在这里返回前台，不展示热启广告',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            const Text('现在按 Home 或上滑回到桌面，等待至少 3 秒，再打开本应用：'
                '停留在本页时应跳过热启广告。适用于登录、支付、通话等需要避免打断的页面。'),
            const SizedBox(height: 24),
            Text('如何屏蔽与恢复', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            const Text('进入前调用 setHotStartAllowed(false)。'
                '等待页面退出，并在 finally 中调用 setHotStartAllowed(true)，恢复热启资格。'
                '返回上一页不会立即弹广告；下次切后台再返回时才检查。'),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const SelectableText(exampleCode,
                  style: TextStyle(
                      fontFamily: 'monospace', fontSize: 13, height: 1.6)),
            ),
            const SizedBox(height: 24),
            const Text('点击左上角返回即可恢复热启。返回首页仍保留热启监听；仅退出登录时，'
                '由 App 调用 TangeAds.disableHotStart() 停止监听。'),
          ],
        ),
      );
}

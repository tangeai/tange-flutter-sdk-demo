import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads_example/app/auth_api.dart';
import 'package:tange_ads_example/app/demo_push.dart';
import 'package:tange_ads_example/app_configuration.dart';

class _Api extends IcamAuthApi {
  final binds = <(String, String)>[];
  @override
  Future<void> bindPush(HostSession session, String channel, String id,
          {bool? isTest}) async =>
      binds.add((session.userId, id));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
      'a late token uses the admitted account and refresh is idempotent',
      (tester) async {
    const channel = MethodChannel('com.tange365.icam365/demo_push');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final first = Completer<Map<String, String>>();
    var calls = 0;
    var currentId = 'new';
    messenger.setMockMethodCallHandler(
        channel,
        (_) async => ++calls == 1
            ? await first.future
            : {'channel': 'aliyun', 'id': currentId});
    final api = _Api();
    final push = DemoPush(api);
    addTearDown(() {
      push.dispose();
      messenger.setMockMethodCallHandler(channel, null);
    });
    HostSession account(String id) => HostSession(
        userId: id,
        token: 'mock',
        nickname: '',
        configuration: DemoAppConfiguration.preset(DemoApiEnvironment.test));
    push.refresh();
    expect(calls, 0);
    push.setSession(account('1'));
    await tester.pump();
    push.setSession(null);
    push.setSession(account('2'));
    first.complete({'channel': 'aliyun', 'id': 'old'});
    await tester.pump();
    push.refresh();
    await tester.pump();
    expect(api.binds, [('2', 'new')]);
    currentId = 'rotated';
    push.refresh();
    await tester.pump();
    expect(api.binds.last, ('2', 'rotated'));
  });
}

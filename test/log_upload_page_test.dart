import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads_example/app/log_upload_page.dart';
import 'package:tange_ads_example/app_configuration.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.tange.ads/logs');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  Widget page({String token = 'private'}) => MaterialApp(
          home: LogUploadPage(
        configuration: DemoAppConfiguration.preset(DemoApiEnvironment.test),
        token: token,
      ));
  testWidgets(
      'upload requires a click, disables duplicates, displays and copies ID',
      (tester) async {
    final pending = Completer<String>();
    final uploads = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'uploadLogs') return null;
      uploads.add(call);
      return pending.future;
    });
    await tester.pumpWidget(page());
    expect(uploads, isEmpty);
    await tester.tap(find.byKey(const ValueKey('upload-logs')));
    await tester.pump();
    expect(find.text('正在上传…'), findsOneWidget);
    expect(uploads.single.arguments['businessApiHost'],
        'https://api-test.tange365.com');
    await tester.tap(find.byKey(const ValueKey('upload-logs')));
    await tester.pump();
    expect(uploads.length, 1);
    pending.complete('42/1105-010203-abcd1234');
    await tester.pumpAndSettle();
    expect(find.text('42/1105-010203-abcd1234'), findsOneWidget);
    String? copied;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments['text'];
      return null;
    });
    await tester.tap(find.text('复制日志 ID'));
    await tester.pump();
    expect(copied, '42/1105-010203-abcd1234');
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });
  testWidgets('failure enables retry and never shows response credentials',
      (tester) async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'uploadLogs') {
        throw PlatformException(code: 'token_failed', message: 'private-token');
      }
      return null;
    });
    await tester.pumpWidget(page());
    await tester.tap(find.byKey(const ValueKey('upload-logs')));
    await tester.pumpAndSettle();
    expect(find.textContaining('获取上传授权失败'), findsOneWidget);
    expect(find.textContaining('private-token'), findsNothing);
    expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('upload-logs')))
            .onPressed,
        isNotNull);
  });
  testWidgets('missing login disables upload and leaving during upload is safe',
      (tester) async {
    await tester.pumpWidget(page(token: ''));
    expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('upload-logs')))
            .onPressed,
        isNull);
    final pending = Completer<String>();
    messenger.setMockMethodCallHandler(channel,
        (call) async => call.method == 'uploadLogs' ? pending.future : null);
    await tester.pumpWidget(page());
    await tester.tap(find.byKey(const ValueKey('upload-logs')));
    await tester.pump();
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    pending.complete('42/id');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

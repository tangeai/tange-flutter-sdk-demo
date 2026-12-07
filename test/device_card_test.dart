import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads_example/app/device_api.dart';
import 'package:tange_ads_example/app/device_card.dart';

void main() {
  testWidgets(
      'offline shared device metadata fits a narrow screen with enlarged text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
            child: Scaffold(
              body: SingleChildScrollView(
                  child: DeviceCard(
                      device: DemoDevice(
                          id: 'test-camera',
                          name: '一个很长很长的设备名称用于检查窄屏布局',
                          product: '室外摄像机',
                          online: false,
                          isOwner: false,
                          batteryPercent: 12,
                          batteryLow: true,
                          offlineAt: DateTime(2026, 11, 6, 8, 9)))),
            ))));
    expect(find.text('共享设备'), findsOneWidget);
    expect(find.text('12%'), findsOneWidget);
    expect(find.text('离线于 2026-11-06 08:09'), findsOneWidget);
    expect(find.text('暂无抓拍'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'unavailable image keeps card and capture time; unknown battery is hidden',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: DeviceCard(
                    device: DemoDevice(
                        id: 'a',
                        name: '',
                        thumbnail: 'https://example.test/missing.jpg',
                        thumbnailAt: DateTime(2026, 11, 6, 8, 9)))))));
    await tester.pumpAndSettle();
    expect(find.text('未命名设备'), findsOneWidget);
    expect(find.text('状态未知'), findsOneWidget);
    expect(find.text('抓拍暂不可用'), findsOneWidget);
    expect(find.text('最近抓拍  2026-11-06 08:09'), findsOneWidget);
    expect(find.text('0%'), findsNothing);
    expect(find.text('共享设备'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

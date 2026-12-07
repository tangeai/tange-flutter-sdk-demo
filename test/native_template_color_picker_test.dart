import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tange_ads_example/app/native_template_color_picker.dart';

void main() {
  Future<void> open(
      WidgetTester tester, TextEditingController controller) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Padding(
                padding: const EdgeInsets.all(16),
                child: NativeTemplateColorField(controller: controller)))));
    await tester.tap(find.byKey(const Key('native-template-pick-color')));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'phone sized picker cancels and commits exact ARGB including alpha',
      (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = TextEditingController(text: '0x8042A5F5');
    addTearDown(controller.dispose);
    await open(tester, controller);
    expect(tester.takeException(), isNull);
    final hex = find.byKey(const Key('native-color-hex'));
    await tester.ensureVisible(hex);
    expect(tester.widget<TextField>(hex).controller!.text, '0x8042A5F5');
    await tester.tap(find.byKey(const Key('native-color-confirm')));
    await tester.pumpAndSettle();
    expect(controller.text, '0x8042A5F5');
    await tester.tap(find.byKey(const Key('native-template-pick-color')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('native-color-swatch-薄荷')));
    await tester.tap(find.byKey(const Key('native-color-swatch-薄荷')));
    await tester.pumpAndSettle();
    expect(controller.text, '0x8042A5F5');
    await tester.tap(find.byKey(const Key('native-color-cancel')));
    await tester.pumpAndSettle();
    expect(controller.text, '0x8042A5F5');
    await tester.tap(find.byKey(const Key('native-template-pick-color')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(hex);
    await tester.enterText(hex, 'invalid');
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('native-color-confirm')))
            .onPressed,
        isNull);
    await tester.enterText(hex, '#4000FF00');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('native-color-confirm')));
    await tester.pumpAndSettle();
    expect(controller.text, '0x4000FF00');
  });

  testWidgets('palette, hue and alpha gestures update the selected color',
      (tester) async {
    final controller = TextEditingController(text: '0xFFFFFFFF');
    addTearDown(controller.dispose);
    await open(tester, controller);
    final palette = find.byKey(const Key('native-color-palette'));
    await tester.ensureVisible(palette);
    final rect = tester.getRect(palette);
    await tester.tapAt(Offset(rect.right - 1, rect.top + 1));
    await tester.pumpAndSettle();
    final hue = find.byKey(const Key('native-color-hue'));
    await tester.ensureVisible(hue);
    await tester.tapAt(tester.getCenter(hue));
    await tester.pumpAndSettle();
    final alpha = find.byKey(const Key('native-color-alpha'));
    await tester.ensureVisible(alpha);
    await tester.tapAt(tester.getCenter(alpha));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('native-color-confirm')));
    await tester.pumpAndSettle();
    final color = Color(int.parse(controller.text.substring(2), radix: 16));
    expect(color.a * 255, inInclusiveRange(126, 129));
    expect(color.r * 255, lessThan(5));
    expect(color.g * 255, greaterThan(245));
    expect(color.b * 255, greaterThan(245));
  });
}

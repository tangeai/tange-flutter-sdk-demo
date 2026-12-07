import 'package:flutter/material.dart';

Color? _parseArgb(String value) {
  final hex =
      value.trim().replaceFirst(RegExp(r'^(0x|#)', caseSensitive: false), '');
  return RegExp(r'^[0-9a-fA-F]{8}$').hasMatch(hex)
      ? Color(int.parse(hex, radix: 16))
      : null;
}

String _argb(Color color) {
  final value = ((color.a * 255).round() << 24) |
      ((color.r * 255).round() << 16) |
      ((color.g * 255).round() << 8) |
      (color.b * 255).round();
  return '0x${value.toRadixString(16).padLeft(8, '0').toUpperCase()}';
}

/// Edits the template draft only. The host still explicitly applies the ad.
class NativeTemplateColorField extends StatelessWidget {
  const NativeTemplateColorField({super.key, required this.controller});
  final TextEditingController controller;

  Future<void> _pick(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final selected = await showDialog<Color>(
        context: context,
        builder: (_) => _ColorPickerDialog(
            initial: _parseArgb(controller.text) ?? Colors.white));
    if (!context.mounted || selected == null) return;
    controller.text = _argb(selected);
  }

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          final color = _parseArgb(value.text);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton(
                  key: const Key('native-template-pick-color'),
                  style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.all(12)),
                  onPressed: () => _pick(context),
                  child: Row(children: [
                    SizedBox(
                        width: 48,
                        height: 40,
                        child: _ColorPreview(color: color ?? Colors.white)),
                    const SizedBox(width: 12),
                    const Expanded(child: Text('选择背景颜色')),
                    const Icon(Icons.colorize),
                  ]),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('native-template-backgroundColor'),
                  controller: controller,
                  decoration: const InputDecoration(
                      labelText: '背景颜色 backgroundColor（ARGB）',
                      helperText: '可使用取色器，也可输入 0xAARRGGBB'),
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  enableSuggestions: false,
                ),
              ]);
        },
      );
}

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.initial});
  final Color initial;
  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  static const _swatches = <String, Color>{
    '纯白': Color(0xFFFFFFFF),
    '浅灰': Color(0xFFF5F5F5),
    '浅蓝': Color(0xFFF2F7FF),
    '奶油': Color(0xFFFFF8E8),
    '薄荷': Color(0xFFE8F5E9),
    '淡紫': Color(0xFFF3E5F5),
    '浅粉': Color(0xFFFFEBEE),
    '透明': Color(0x00FFFFFF),
  };
  late HSVColor _hsv;
  late Color _color;
  late final TextEditingController _hex;
  String? _error;

  @override
  void initState() {
    super.initState();
    _color = widget.initial;
    _hsv = HSVColor.fromColor(_color);
    _hex = TextEditingController(text: _argb(_color));
  }

  void _select(Color color, {HSVColor? hsv, bool updateText = true}) {
    setState(() {
      _color = color;
      _hsv = hsv ?? HSVColor.fromColor(color);
      _error = null;
      if (updateText) _hex.text = _argb(color);
    });
  }

  void _adjust(HSVColor hsv) => _select(hsv.toColor(), hsv: hsv);

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('背景颜色取色器'),
        content: SizedBox(
            width: 320,
            child: SingleChildScrollView(
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('点击或拖动色板选色', style: TextStyle(fontSize: 13)),
                    const SizedBox(height: 8),
                    LayoutBuilder(builder: (context, constraints) {
                      const height = 140.0;
                      void change(Offset position) => _adjust(_hsv
                          .withSaturation((position.dx / constraints.maxWidth)
                              .clamp(0.0, 1.0))
                          .withValue(
                              1 - (position.dy / height).clamp(0.0, 1.0)));
                      return Semantics(
                          label: '饱和度与明度色板',
                          child: GestureDetector(
                            key: const Key('native-color-palette'),
                            onPanDown: (details) =>
                                change(details.localPosition),
                            onPanUpdate: (details) =>
                                change(details.localPosition),
                            child: CustomPaint(
                                size: Size(constraints.maxWidth, height),
                                painter: _PalettePainter(_hsv)),
                          ));
                    }),
                    const SizedBox(height: 8),
                    Text('色相 ${_hsv.hue.round()}°'),
                    Stack(alignment: Alignment.center, children: [
                      Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Container(
                              height: 12,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                gradient: const LinearGradient(colors: [
                                  Color(0xFFFF0000),
                                  Color(0xFFFFFF00),
                                  Color(0xFF00FF00),
                                  Color(0xFF00FFFF),
                                  Color(0xFF0000FF),
                                  Color(0xFFFF00FF),
                                  Color(0xFFFF0000)
                                ]),
                              ))),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                            activeTrackColor: Colors.transparent,
                            inactiveTrackColor: Colors.transparent,
                            thumbColor:
                                HSVColor.fromAHSV(1, _hsv.hue, 1, 1).toColor()),
                        child: Slider(
                            key: const Key('native-color-hue'),
                            value: _hsv.hue,
                            min: 0,
                            max: 360,
                            semanticFormatterCallback: (value) =>
                                '色相 ${value.round()} 度',
                            onChanged: (value) => _adjust(_hsv.withHue(value))),
                      ),
                    ]),
                    Text('不透明度 ${(_color.a * 100).round()}%'),
                    Slider(
                        key: const Key('native-color-alpha'),
                        value: (_color.a * 255).roundToDouble(),
                        max: 255,
                        divisions: 255,
                        semanticFormatterCallback: (value) =>
                            '不透明度 ${(value / 255 * 100).round()}%',
                        onChanged: (value) =>
                            _adjust(_hsv.withAlpha(value.round() / 255))),
                    Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _swatches.entries
                            .map((entry) => Semantics(
                                  selected: _color == entry.value,
                                  child: Tooltip(
                                      message: entry.key,
                                      child: InkWell(
                                        key: Key(
                                            'native-color-swatch-${entry.key}'),
                                        onTap: () => _select(entry.value),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Padding(
                                            padding: const EdgeInsets.all(4),
                                            child: SizedBox(
                                                width: 40,
                                                height: 40,
                                                child: _ColorPreview(
                                                    color: entry.value,
                                                    child: _color == entry.value
                                                        ? const Icon(
                                                            Icons.check,
                                                            color:
                                                                Colors.black87,
                                                            size: 20)
                                                        : null))),
                                      )),
                                ))
                            .toList()),
                    const SizedBox(height: 12),
                    TextField(
                        key: const Key('native-color-hex'),
                        controller: _hex,
                        decoration: InputDecoration(
                            labelText: 'ARGB 颜色值', errorText: _error),
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.done,
                        onChanged: (value) {
                          final color = _parseArgb(value);
                          if (color != null) {
                            _select(color, updateText: false);
                          } else {
                            setState(
                                () => _error = '请输入 8 位 ARGB，例如 0xFFFFFFFF');
                          }
                        }),
                    const SizedBox(height: 12),
                    SizedBox(
                        height: 42,
                        child: _ColorPreview(
                            color: _color,
                            child: Text('颜色预览',
                                style: TextStyle(
                                    color:
                                        Color.alphaBlend(_color, Colors.white)
                                                    .computeLuminance() >
                                                0.4
                                            ? Colors.black87
                                            : Colors.white)))),
                    const SizedBox(height: 8),
                    const Text('广告文字为深色，建议使用浅色背景。',
                        style: TextStyle(fontSize: 12)),
                  ]),
            )),
        actions: [
          TextButton(
              key: const Key('native-color-cancel'),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消')),
          FilledButton(
              key: const Key('native-color-confirm'),
              onPressed: _error != null
                  ? null
                  : () => Navigator.of(context).pop(_color),
              child: const Text('使用此颜色')),
        ],
      );

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }
}

class _ColorPreview extends StatelessWidget {
  const _ColorPreview({required this.color, this.child});
  final Color color;
  final Widget? child;
  @override
  Widget build(BuildContext context) => ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: CustomPaint(
          painter: const _CheckerPainter(),
          child: DecoratedBox(
              decoration: BoxDecoration(
                  color: color,
                  border: Border.all(color: Colors.black12),
                  borderRadius: BorderRadius.circular(6)),
              child: Center(child: child))));
}

class _CheckerPainter extends CustomPainter {
  const _CheckerPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final paint = Paint()..color = const Color(0xFFDADADA);
    for (var y = 0; y < size.height; y += 8) {
      for (var x = 0; x < size.width; x += 8) {
        if ((x ~/ 8 + y ~/ 8).isEven) {
          canvas.drawRect(
              Rect.fromLTWH(x.toDouble(), y.toDouble(), 8, 8), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_CheckerPainter oldDelegate) => false;
}

class _PalettePainter extends CustomPainter {
  const _PalettePainter(this.hsv);
  final HSVColor hsv;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(colors: [
            Colors.white,
            HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor()
          ]).createShader(rect));
    canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.black]).createShader(rect));
    final point =
        Offset(hsv.saturation * size.width, (1 - hsv.value) * size.height);
    canvas.drawCircle(
        point,
        7,
        Paint()
          ..color = Colors.black54
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
    canvas.drawCircle(
        point,
        7,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_PalettePainter oldDelegate) => oldDelegate.hsv != hsv;
}

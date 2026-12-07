import 'package:flutter/material.dart';
import 'package:tange_ads/tange_ads.dart';
import 'native_template_color_picker.dart';

/// Host-side example form. Rendering and validation rules belong to the SDK.
class NativeTemplateEditor extends StatefulWidget {
  const NativeTemplateEditor(
      {super.key,
      required this.value,
      required this.adWidth,
      required this.onApply});
  final TangeNativeTemplateSpec value;
  final double adWidth;
  final ValueChanged<TangeNativeTemplateSpec> onApply;

  @override
  State<NativeTemplateEditor> createState() => _NativeTemplateEditorState();
}

class _NativeTemplateEditorState extends State<NativeTemplateEditor> {
  static const _presets = <String, TangeNativeTemplateSpec>{
    '默认横向卡片': TangeNativeTemplateSpec(),
    '上图下文': TangeNativeTemplateSpec(
        layout: TangeNativeLayout.imageTop,
        height: 360,
        padding: EdgeInsets.all(16),
        mediaAspectRatio: 16 / 9,
        titleMaxLines: 1,
        titleTextSize: 18,
        descriptionTextSize: 13,
        backgroundColor: 0xFFF2F7FF,
        cornerRadius: 16),
    '紧凑卡片': TangeNativeTemplateSpec(
        height: 120,
        padding: EdgeInsets.all(8),
        mediaWidth: 88,
        titleMaxLines: 1,
        descriptionMaxLines: 2,
        titleTextSize: 14,
        descriptionTextSize: 11,
        ctaTextSize: 12,
        backgroundColor: 0xFFF5F5F5,
        cornerRadius: 4,
        showIcon: false,
        showAdvertiser: false),
    '大字宽图卡片': TangeNativeTemplateSpec(
        height: 220,
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        mediaWidth: 144,
        mediaAspectRatio: 4 / 3,
        titleMaxLines: 2,
        descriptionMaxLines: 3,
        titleTextSize: 20,
        descriptionTextSize: 14,
        ctaTextSize: 16,
        backgroundColor: 0xFFFFF8E8,
        cornerRadius: 20),
  };
  static const _labels = <String, String>{
    'height': '卡片高度 height',
    'paddingLeft': '左内边距 padding.left',
    'paddingTop': '上内边距 padding.top',
    'paddingRight': '右内边距 padding.right',
    'paddingBottom': '下内边距 padding.bottom',
    'mediaWidth': '左图宽度 mediaWidth',
    'mediaAspectRatio': '宽高比 mediaAspectRatio',
    'titleMaxLines': '标题行数 titleMaxLines',
    'descriptionMaxLines': '描述行数 descriptionMaxLines',
    'titleTextSize': '标题字号 titleTextSize',
    'descriptionTextSize': '描述字号 descriptionTextSize',
    'ctaTextSize': '按钮字号 ctaTextSize',
    'backgroundColor': '背景颜色 backgroundColor（ARGB）',
    'cornerRadius': '圆角 cornerRadius',
  };
  final _fields = <String, TextEditingController>{};
  late TangeNativeLayout _layout;
  late bool _showIcon, _showAdvertiser;
  String? _preset = '默认横向卡片';
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final key in _labels.keys) {
      _fields[key] = TextEditingController();
    }
    _fill(widget.value);
  }

  void _fill(TangeNativeTemplateSpec spec) {
    _layout = spec.layout;
    _showIcon = spec.showIcon;
    _showAdvertiser = spec.showAdvertiser;
    final values = <String, Object>{
      ...spec.toMap(),
      'paddingLeft': spec.padding.left,
      'paddingTop': spec.padding.top,
      'paddingRight': spec.padding.right,
      'paddingBottom': spec.padding.bottom,
      'backgroundColor':
          '0x${spec.backgroundColor.toRadixString(16).padLeft(8, '0').toUpperCase()}',
    };
    for (final entry in _fields.entries) {
      entry.value.text = values[entry.key].toString();
    }
    _error = null;
  }

  void _apply() {
    double number(String key) {
      final n = double.tryParse(_fields[key]!.text.trim());
      if (n == null || !n.isFinite) {
        throw FormatException('${_labels[key]}：请填写有效数字');
      }
      return n;
    }

    int integer(String key) {
      final n = int.tryParse(_fields[key]!.text.trim());
      if (n == null) throw FormatException('${_labels[key]}：请填写整数');
      return n;
    }

    try {
      final color = _fields['backgroundColor']!
          .text
          .trim()
          .replaceFirst(RegExp(r'^(0x|#)', caseSensitive: false), '');
      if (!RegExp(r'^[0-9a-fA-F]{8}$').hasMatch(color)) {
        throw const FormatException('背景颜色请填写 8 位 ARGB，例如 0xFFFFFFFF');
      }
      final spec = TangeNativeTemplateSpec(
        layout: _layout,
        height: number('height'),
        padding: EdgeInsets.fromLTRB(
            number('paddingLeft'),
            number('paddingTop'),
            number('paddingRight'),
            number('paddingBottom')),
        mediaWidth: number('mediaWidth'),
        mediaAspectRatio: number('mediaAspectRatio'),
        titleMaxLines: integer('titleMaxLines'),
        descriptionMaxLines: integer('descriptionMaxLines'),
        titleTextSize: number('titleTextSize'),
        descriptionTextSize: number('descriptionTextSize'),
        ctaTextSize: number('ctaTextSize'),
        backgroundColor: int.parse(color, radix: 16),
        cornerRadius: number('cornerRadius'),
        showIcon: _showIcon,
        showAdvertiser: _showAdvertiser,
      );
      final error = spec.validationError(width: widget.adWidth);
      if (error != null) throw FormatException(error);
      FocusScope.of(context).unfocus();
      setState(() => _error = null);
      widget.onApply(spec);
    } on FormatException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('模板参数', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                const Text(
                    '选择示例会填入参数；编辑后点击确定才应用。尺寸为逻辑像素，颜色为 ARGB。Express 广告使用渠道布局。'),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  key: const Key('native-template-preset'),
                  value: _preset,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: '参数示例'),
                  items: _presets.keys
                      .map((name) =>
                          DropdownMenuItem(value: name, child: Text(name)))
                      .toList(),
                  onChanged: (name) {
                    if (name != null) {
                      setState(() {
                        _preset = name;
                        _fill(_presets[name]!);
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<TangeNativeLayout>(
                  key: const Key('native-template-layout'),
                  value: _layout,
                  decoration: const InputDecoration(labelText: '布局 layout'),
                  items: const [
                    DropdownMenuItem(
                        value: TangeNativeLayout.imageLeft,
                        child: Text('左图右文 imageLeft')),
                    DropdownMenuItem(
                        value: TangeNativeLayout.imageTop,
                        child: Text('上图下文 imageTop')),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _layout = value);
                  },
                ),
                const SizedBox(height: 16),
                NativeTemplateColorField(
                    controller: _fields['backgroundColor']!),
                for (final entry in _labels.entries
                    .where((entry) => entry.key != 'backgroundColor'))
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: TextField(
                      key: Key('native-template-${entry.key}'),
                      controller: _fields[entry.key],
                      decoration: InputDecoration(
                          labelText: entry.value,
                          helperText: entry.key == 'mediaWidth'
                              ? '仅左图右文生效；素材在可用空间内等比缩放'
                              : null),
                      keyboardType: entry.key == 'backgroundColor'
                          ? TextInputType.text
                          : const TextInputType.numberWithOptions(
                              decimal: true),
                      textInputAction: TextInputAction.next,
                    ),
                  ),
                SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    key: const Key('native-template-showIcon'),
                    title: const Text('显示图标 showIcon'),
                    value: _showIcon,
                    onChanged: (value) => setState(() => _showIcon = value)),
                SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    key: const Key('native-template-showAdvertiser'),
                    title: const Text('显示广告主 showAdvertiser'),
                    value: _showAdvertiser,
                    onChanged: (value) =>
                        setState(() => _showAdvertiser = value)),
                if (_error != null)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(_error!,
                          key: const Key('native-template-error'),
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error))),
                SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                        key: const Key('native-template-apply'),
                        onPressed: _apply,
                        icon: const Icon(Icons.check),
                        label: const Text('确定并刷新广告'))),
              ],
            )),
      );

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }
}

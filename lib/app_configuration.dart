import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tange_ads/tange_ads.dart';

enum DemoApiEnvironment { production, test }

extension DemoApiEnvironmentDetails on DemoApiEnvironment {
  String get label => switch (this) {
        DemoApiEnvironment.production => '正式环境',
        DemoApiEnvironment.test => '测试环境',
      };

  String get openApiHost => switch (this) {
        DemoApiEnvironment.production => 'https://openapi-cn01.tange365.com',
        DemoApiEnvironment.test => 'https://openapi-test.tange365.com',
      };

  String get defaultAppId => switch (this) {
        DemoApiEnvironment.production => 'YOUR_PRODUCTION_APP_ID',
        DemoApiEnvironment.test => 'YOUR_TEST_APP_ID',
      };
}

@immutable
class DemoAppConfiguration {
  const DemoAppConfiguration({
    required this.environment,
    required this.appId,
    required this.packageName,
    this.resolvedOpenApiHost,
  });

  static const packageNameDefault = 'com.tange365.icam365';

  factory DemoAppConfiguration.preset(DemoApiEnvironment environment) =>
      DemoAppConfiguration(
        environment: environment,
        appId: environment.defaultAppId,
        packageName: packageNameDefault,
      );

  final DemoApiEnvironment environment;
  final String appId;
  final String packageName;

  /// Runtime EP result only. Persist identity/environment, never a discovered domain.
  final String? resolvedOpenApiHost;
  String get openApiHost => resolvedOpenApiHost ?? environment.openApiHost;
  TangeServiceEnvironment get serviceEnvironment =>
      environment == DemoApiEnvironment.production
          ? TangeServiceEnvironment.production
          : TangeServiceEnvironment.test;
  DemoAppConfiguration withOpenApiHost(String host) => DemoAppConfiguration(
      environment: environment,
      appId: appId,
      packageName: packageName,
      resolvedOpenApiHost: host);

  String get summary => '${environment.label} · App ID $appId\n'
      '$packageName';

  @override
  bool operator ==(Object other) =>
      other is DemoAppConfiguration &&
      environment == other.environment &&
      appId == other.appId &&
      packageName == other.packageName;

  @override
  int get hashCode => Object.hash(environment, appId, packageName);
}

final class DemoAppConfigurationStore {
  const DemoAppConfigurationStore._();

  static const _environmentKey = 'tange_demo_api_environment';
  static const _configurationKey = 'tange_demo_app_configuration';
  static const _appIdKey = 'tange_demo_app_id';
  static const _packageNameKey = 'tange_demo_package_name';

  static Future<DemoAppConfiguration> load() async {
    final preferences = await SharedPreferences.getInstance();
    Map<String, dynamic>? saved;
    final json = preferences.getString(_configurationKey);
    if (json != null) {
      try {
        final decoded = jsonDecode(json);
        if (decoded is Map<String, dynamic>) saved = decoded;
      } on FormatException {
        // Older installations still have separate preference keys.
      }
    }
    String? read(String key) => saved == null
        ? preferences.getString(key)
        : saved[key] is String
            ? saved[key] as String
            : null;
    final environment = DemoApiEnvironment.values.firstWhere(
      (value) => value.name == read(_environmentKey),
      orElse: () => DemoApiEnvironment.test,
    );
    final preset = DemoAppConfiguration.preset(environment);
    return DemoAppConfiguration(
      environment: environment,
      appId: _nonEmpty(read(_appIdKey), preset.appId),
      packageName: _nonEmpty(
        read(_packageNameKey),
        preset.packageName,
      ),
    );
  }

  static Future<void> save(DemoAppConfiguration configuration) async {
    final appId = configuration.appId.trim();
    final packageName = configuration.packageName.trim();
    if (appId.isEmpty || packageName.isEmpty) {
      throw ArgumentError('App ID 和包名不能为空');
    }
    final preferences = await SharedPreferences.getInstance();
    // Save the environment and identity as one value, keeping legacy reads above.
    final saved = await preferences.setString(
        _configurationKey,
        jsonEncode({
          _environmentKey: configuration.environment.name,
          _appIdKey: appId,
          _packageNameKey: packageName,
        }));
    if (!saved) throw StateError('配置保存失败，请重试');
  }

  static String _nonEmpty(String? value, String fallback) {
    final normalized = value?.trim() ?? '';
    return normalized.isEmpty ? fallback : normalized;
  }
}

class DemoAppConfigurationPage extends StatefulWidget {
  const DemoAppConfigurationPage({
    super.key,
    required this.initialConfiguration,
  });

  final DemoAppConfiguration initialConfiguration;

  @override
  State<DemoAppConfigurationPage> createState() =>
      _DemoAppConfigurationPageState();
}

class _DemoAppConfigurationPageState extends State<DemoAppConfigurationPage> {
  late DemoApiEnvironment environment;
  late final TextEditingController appIdController;
  late final TextEditingController packageNameController;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    environment = widget.initialConfiguration.environment;
    appIdController = TextEditingController(
      text: widget.initialConfiguration.appId,
    );
    packageNameController = TextEditingController(
      text: widget.initialConfiguration.packageName,
    );
  }

  void selectEnvironment(DemoApiEnvironment value) {
    if (value == environment) return;
    final preset = DemoAppConfiguration.preset(value);
    setState(() {
      environment = value;
      appIdController.text = preset.appId;
      packageNameController.text = preset.packageName;
    });
  }

  Future<void> save() async {
    if (saving) return;
    final appId = appIdController.text.trim();
    final packageName = packageNameController.text.trim();
    if (appId.isEmpty || packageName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('App ID 和包名不能为空')),
      );
      return;
    }
    setState(() => saving = true);
    final configuration = DemoAppConfiguration(
      environment: environment,
      appId: appId,
      packageName: packageName,
    );
    try {
      await DemoAppConfigurationStore.save(configuration);
      if (!mounted) return;
      Navigator.of(context).pop(configuration);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('保存失败：$error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !saving,
        child: Scaffold(
          appBar: AppBar(title: const Text('应用配置')),
          body: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Text('平台环境'),
              const SizedBox(height: 8),
              SegmentedButton<DemoApiEnvironment>(
                segments: DemoApiEnvironment.values
                    .map(
                      (value) => ButtonSegment(
                        value: value,
                        label: Text(value.label),
                      ),
                    )
                    .toList(),
                selected: {environment},
                onSelectionChanged: saving
                    ? null
                    : (selection) => selectEnvironment(selection.single),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: appIdController,
                onChanged: (_) => setState(() {}),
                enabled: !saving,
                decoration: const InputDecoration(
                  labelText: 'App ID',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: packageNameController,
                onChanged: (_) => setState(() {}),
                enabled: !saving,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: '包名',
                  helperText: '配置请求标识，不修改安装包名 / Bundle ID',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              SelectableText(
                  'Open API：${environment == widget.initialConfiguration.environment ? widget.initialConfiguration.openApiHost : environment.openApiHost}'),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: saving ? null : save,
                child: Text(saving ? '正在保存' : '保存配置'),
              ),
              const SizedBox(height: 12),
              const Text('切换环境会填入对应预设，App ID 和包名仍可修改。'
                  '配置发生变化时，保存后需要重新启动应用；iPhone 会提示手动关闭后重新打开。'),
            ],
          ),
        ),
      );

  @override
  void dispose() {
    appIdController.dispose();
    packageNameController.dispose();
    super.dispose();
  }
}

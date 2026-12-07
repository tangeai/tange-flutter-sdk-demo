import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';
import 'package:tange_ads/tange_ads.dart';

import '../app_configuration.dart';
import 'auth_api.dart';
import 'login_credentials.dart';
import 'launch_branding.dart';

Future<void> openHostAgreement(
    BuildContext context, IcamAuthApi api, DemoAppConfiguration configuration,
    {required bool privacy}) async {
  try {
    final uri = await api.agreementUrl(configuration, privacy: privacy);
    if (!await launchUrl(uri, mode: LaunchMode.inAppBrowserView)) {
      throw const HostAuthException('无法打开协议，请稍后重试');
    }
  } on Object catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:
            Text(error is HostAuthException ? error.message : '无法打开协议，请稍后重试'),
      ));
    }
  }
}

class HostLoginPage extends StatefulWidget {
  const HostLoginPage({
    super.key,
    required this.configuration,
    required this.api,
    required this.privacyAccepted,
    required this.onConsent,
    required this.onAuthenticated,
    required this.onConfigure,
    this.initialError,
    this.initialUsername = '',
    this.initialAreaCode = '86',
  });

  final DemoAppConfiguration configuration;
  final IcamAuthApi api;
  final bool privacyAccepted;
  final VoidCallback onConsent;
  final Future<void> Function(HostSession, HostLoginCredentials?)
      onAuthenticated;
  final VoidCallback onConfigure;
  final String? initialError;
  final String initialUsername;
  final String initialAreaCode;

  @override
  State<HostLoginPage> createState() => _HostLoginPageState();
}

class _HostLoginPageState extends State<HostLoginPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _areaCode = TextEditingController(text: '86');
  bool _obscure = true;
  bool _busy = false;
  bool _policyBusy = false;
  late bool _agreed;
  String? _error;

  @override
  void initState() {
    super.initState();
    _agreed = widget.privacyAccepted;
    _error = widget.initialError;
    _username.text = widget.initialUsername;
    _areaCode.text = widget.initialAreaCode;
  }

  @override
  void didUpdateWidget(HostLoginPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.privacyAccepted && widget.privacyAccepted) _agreed = true;
    if (oldWidget.configuration != widget.configuration) {
      _password.clear();
      _username.clear();
      _areaCode.text = '86';
      _error = null;
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!widget.privacyAccepted) {
      widget.onConsent();
      return;
    }
    if (!_agreed) {
      setState(() => _error = '请先阅读并勾选用户协议和隐私政策');
      return;
    }
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final credentials = HostLoginCredentials(
        username: _username.text.trim(),
        password: _password.text,
        areaCode: _areaCode.text.trim(),
      );
      final session = await widget.api.login(
        configuration: widget.configuration,
        username: credentials.username,
        password: credentials.password,
        areaCode: credentials.areaCode,
        consentAccepted: widget.privacyAccepted && _agreed,
      );
      if (!mounted) return;
      await widget.onAuthenticated(session, credentials);
      _password.clear();
    } on Object catch (error) {
      if (mounted) {
        setState(() => _error =
            error is HostAuthException ? error.message : '无法保存登录状态，请重试');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _policy(bool privacy) async {
    if (_policyBusy) return;
    setState(() => _policyBusy = true);
    await openHostAgreement(context, widget.api, widget.configuration,
        privacy: privacy);
    if (mounted) setState(() => _policyBusy = false);
  }

  Future<void> _scanLogin() async {
    if (_busy) return;
    if (!widget.privacyAccepted) {
      widget.onConsent();
      return;
    }
    if (!_agreed) {
      setState(() => _error = '请先阅读并勾选用户协议和隐私政策');
      return;
    }
    final configuration = widget.configuration;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final code = await TangeDiagnostics.scanCode();
      if (!mounted || code == null) return;
      if (configuration != widget.configuration) {
        throw const HostAuthException('应用配置已变化，请重新扫码');
      }
      final identity = await TangeDiagnostics.authenticate(
          code,
          TangeDiagnosticsOptions(
            scope: TangeAdConfigScope(
                openApiHost: configuration.openApiHost,
                appId: configuration.appId,
                packageName: configuration.packageName),
            environment: configuration.environment.name,
            businessApiHost:
                IcamAuthApi.host(configuration.environment).toString(),
          ));
      if (!mounted || configuration != widget.configuration) return;
      await widget.onAuthenticated(
          HostSession(
              userId: identity.userId.toString(),
              token: identity.token,
              nickname: '',
              configuration: widget.configuration),
          null);
    } on Object catch (error) {
      if (mounted) {
        setState(() => _error = switch (error) {
              PlatformException(:final message) => message ?? '扫码登录失败，请重试',
              HostAuthException(:final message) => message,
              _ => '扫码登录失败，请检查网络或重新生成调试码',
            });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF8FAFF),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          actions: [
            TextButton.icon(
              onPressed: _busy ? null : widget.onConfigure,
              icon: const Icon(Icons.tune, size: 18),
              label: Text(widget.configuration.environment.label),
            ),
            const SizedBox(width: 12)
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 16, 28, 32),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: HostBrandMark()),
                      const SizedBox(height: 24),
                      const Text('欢迎登录',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 30, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      const Text('Tange·广告SDK演示',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Color(0xFF697386), fontSize: 15)),
                      const SizedBox(height: 36),
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                                width: 80,
                                child: TextFormField(
                                  controller: _areaCode,
                                  enabled: !_busy,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                      labelText: '区号', prefixText: '+'),
                                  validator: (v) => RegExp(r'^\d{1,4}$')
                                          .hasMatch(v?.trim() ?? '')
                                      ? null
                                      : '区号无效',
                                )),
                            const SizedBox(width: 12),
                            Expanded(
                                child: TextFormField(
                              key: const Key('login-account'),
                              controller: _username,
                              enabled: !_busy,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autocorrect: false,
                              decoration:
                                  const InputDecoration(labelText: '手机号或邮箱'),
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? '请输入账号'
                                  : null,
                            )),
                          ]),
                      const SizedBox(height: 18),
                      TextFormField(
                        key: const Key('login-password'),
                        controller: _password,
                        enabled: !_busy,
                        obscureText: _obscure,
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: '密码',
                          suffixIcon: IconButton(
                            tooltip: _obscure ? '显示密码' : '隐藏密码',
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                            icon: Icon(_obscure
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined),
                          ),
                        ),
                        validator: (v) =>
                            v == null || v.isEmpty ? '请输入密码' : null,
                      ),
                      const SizedBox(height: 18),
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Checkbox(
                              key: const Key('login-agreement'),
                              value: _agreed && widget.privacyAccepted,
                              onChanged: _busy
                                  ? null
                                  : (value) {
                                      if (!widget.privacyAccepted) {
                                        widget.onConsent();
                                        return;
                                      }
                                      setState(() => _agreed = value ?? false);
                                    },
                            ),
                            Expanded(
                                child: Padding(
                              padding: const EdgeInsets.only(top: 7),
                              child: Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    const Text('我已阅读并同意',
                                        style: TextStyle(fontSize: 13)),
                                    _agreementLink('《用户协议》', false),
                                    const Text('和',
                                        style: TextStyle(fontSize: 13)),
                                    _agreementLink('《隐私政策》', true),
                                  ]),
                            )),
                          ]),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(_error!,
                              key: const Key('login-error'),
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.error)),
                        ),
                      const SizedBox(height: 24),
                      FilledButton(
                        key: const Key('login-submit'),
                        onPressed: _busy ? null : _submit,
                        style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52)),
                        child: _busy
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const Text('登录', style: TextStyle(fontSize: 17)),
                      ),
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        key: const Key('login-scan-code'),
                        onPressed: _busy ? null : _scanLogin,
                        icon: const Icon(Icons.qr_code_scanner),
                        label: const Text('扫描调试二维码'),
                      ),
                      const SizedBox(height: 16),
                      const Text('登录成功后安全保存身份，下次启动恢复登录',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 12, color: Color(0xFF697386))),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _agreementLink(String title, bool privacy) => TextButton(
        onPressed: _policyBusy || _busy ? null : () => _policy(privacy),
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(0, 32),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: const TextStyle(fontSize: 13),
        ),
        child: Text(title),
      );

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _areaCode.dispose();
    super.dispose();
  }
}

class HostBrandMark extends StatelessWidget {
  const HostBrandMark({super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: 76,
        height: 76,
        decoration: BoxDecoration(
            color: const Color(0xFF2F6BFF),
            borderRadius: BorderRadius.circular(22)),
        child:
            const Icon(Icons.videocam_outlined, size: 42, color: Colors.white),
      );
}

class HostLaunchPage extends StatelessWidget {
  const HostLaunchPage(
      {super.key, this.error, this.onRetry, this.autoLogin = false});
  final String? error;
  final VoidCallback? onRetry;
  final bool autoLogin;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: AppLaunchBackground(
            child: SafeArea(
                child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        if (error == null) ...[
                          const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2)),
                          if (autoLogin) ...[
                            const SizedBox(height: 16),
                            const Text('正在自动登录…'),
                          ],
                        ] else ...[
                          Text(error!, textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          FilledButton(
                              onPressed: onRetry, child: const Text('重试')),
                        ],
                      ]),
                    )))),
      );
}

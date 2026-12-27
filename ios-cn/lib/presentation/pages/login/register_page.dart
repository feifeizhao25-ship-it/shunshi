import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/network/api_client.dart';
import '../../../data/storage/storage_manager.dart';
import '../../account/auth_session.dart';
import '../profile/profile_resume.dart';

/// 备案号由主人提供。空着时页脚不展示任何号码。
const String icpFilingNumber = '';

/// 生成式人工智能备案号同样等主人给，默认空。
const String generativeAiFilingNumber = '';

typedef RegisterSubmit = Future<Map<String, dynamic>?> Function({
  required String email,
  required String password,
  String? name,
});

class FilingSlot extends StatelessWidget {
  const FilingSlot({super.key, this.icp = icpFilingNumber, this.generativeAi = generativeAiFilingNumber});

  final String icp;
  final String generativeAi;

  @override
  Widget build(BuildContext context) {
    final lines = <String>[
      if (icp.trim().isNotEmpty) icp.trim(),
      if (generativeAi.trim().isNotEmpty) generativeAi.trim(),
    ];
    if (lines.isEmpty) {
      return const SizedBox(key: Key('filing-slot'), width: double.infinity, height: 8);
    }
    return Padding(
      key: const Key('filing-slot'),
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        lines.join('\n'),
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, height: 1.4, color: Theme.of(context).colorScheme.outline),
      ),
    );
  }
}

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, this.submit});

  final RegisterSubmit? submit;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _agreed = false;
  bool _ageConfirmed = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (!_ageConfirmed) {
      setState(() => _error = '请确认你已年满 16 周岁');
      return;
    }
    if (!_agreed) {
      setState(() => _error = '请先阅读并同意《用户协议》和《隐私政策》');
      return;
    }
    if (email.isEmpty || !email.contains('@') || password.length < 8) {
      setState(() => _error = '请填写邮箱，密码至少 8 位');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final send = widget.submit ?? _postRegister;
      final payload = await send(email: email, password: password, name: _name.text.trim());
      if (!mounted) return;
      await _persistAndEnter(payload);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = '注册没有完成，请稍后重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _persistAndEnter(Map<String, dynamic>? payload) async {
    final data = payload ?? const <String, dynamic>{};
    final nested = data['data'] is Map ? Map<String, dynamic>.from(data['data'] as Map) : data;
    final token = (data['access_token'] ?? nested['access_token'] ?? nested['token'] ?? data['token']) as String?;
    final refresh = (nested['refresh_token'] ?? data['refresh_token']) as String?;
    final user = nested['user'] is Map ? Map<String, dynamic>.from(nested['user'] as Map) : null;
    if (token != null && token.isNotEmpty) {
      await StorageManager.user.saveToken(token);
      await StorageManager.user.setLoggedIn(true);
    }
    if (refresh != null && refresh.isNotEmpty) {
      await StorageManager.user.saveRefreshToken(refresh);
    }
    if (user != null) {
      await StorageManager.user.saveUserInfo(user);
    }
    if (!mounted) return;
    try {
      ProviderScope.containerOf(context).read(authSessionProvider).markLoggedIn();
    } catch (_) {}
    if (!mounted) return;
    if (token == null || token.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('注册成功')));
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final resume = await resumeProfileAfterLogin(ApiClient());
    if (!mounted) return;
    final openSetup = shouldOpenProfileSetup(
      resume,
      localComplete: prefs.getBool('profile_completed') ?? false,
    );
    context.go(openSetup ? '/profile-setup' : '/home');
  }

  Future<Map<String, dynamic>?> _postRegister({required String email, required String password, String? name}) async {
    final response = await ApiClient().post('/auth/register', data: {
      'email': email,
      'password': password,
      if (name != null && name.isNotEmpty) 'name': name,
    });
    final body = response.data;
    if (body is Map<String, dynamic>) return body;
    if (body is Map) return Map<String, dynamic>.from(body);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final canSubmit = _agreed && _ageConfirmed && !_busy;
    return Scaffold(
      appBar: AppBar(title: const Text('注册')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Text('使用邮箱和密码注册。若当前环境尚未开通短信验证码，也可以从这里完成注册。'),
          ),
          TextField(
            key: const Key('register-email'),
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: '邮箱'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('register-password'),
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: '密码'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('register-name'),
            controller: _name,
            decoration: const InputDecoration(labelText: '怎么称呼你（可不填）'),
          ),
          const SizedBox(height: 16),
          CheckboxListTile(
            key: const Key('register-age'),
            value: _ageConfirmed,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: _busy ? null : (value) => setState(() => _ageConfirmed = value ?? false),
            title: const Text('我已年满 16 周岁。本应用不面向未满 16 周岁的未成年人；16 至 17 周岁使用时应有监护人知情和指导。'),
          ),
          CheckboxListTile(
            key: const Key('register-consent'),
            value: _agreed,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: _busy ? null : (value) => setState(() => _agreed = value ?? false),
            title: const Text('我已阅读并同意《隐私政策》和《用户协议》'),
          ),
          Row(
            children: [
              TextButton(onPressed: () => context.push('/privacy-policy'), child: const Text('隐私政策')),
              TextButton(onPressed: () => context.push('/terms-and-conditions'), child: const Text('用户协议')),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_error!, key: const Key('register-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          FilledButton(
            key: const Key('register-submit'),
            onPressed: canSubmit ? _submit : null,
            child: Text(_busy ? '正在注册' : '注册'),
          ),
          const FilingSlot(),
        ],
      ),
    );
  }
}

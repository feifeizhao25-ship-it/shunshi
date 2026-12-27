// lib/presentation/pages/login/login_page.dart
//
// 顺时登录页 — 手机号验证码 / 密码 / 微信 / 游客
// 设计风格: ShunshiColors (鼠尾草绿, 米白), 大留白, 柔和输入框

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../account/auth_session.dart';
import '../profile/profile_resume.dart';
import '../../../design_system/app_colors.dart';
import '../../../core/theme/shunshi_spacing.dart';
import '../../../core/theme/shunshi_text_styles.dart';
import '../../../data/network/api_client.dart';
import '../../../data/network/sms_send_error.dart';
import '../../../data/storage/login_session.dart';

/// 第三方微信登录。编译参数 WECHAT_LOGIN_ENABLED，默认关闭。
const bool kWechatLoginEnabled = bool.fromEnvironment(
  'WECHAT_LOGIN_ENABLED',
  defaultValue: false,
);

/// 登录方式
enum _LoginMode { sms, password, email }

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  _LoginMode _mode = _LoginMode.sms;
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();

  bool _isLoading = false;
  bool _codeSent = false;
  bool _smsUnavailable = false;
  int _countdown = 0;
  String? _errorMessage;

  @override
  void dispose() {
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  /// 发送验证码
  Future<void> _sendCode() async {
    final phone = _phoneController.text.trim();
    if (phone.length < 11) {
      setState(() => _errorMessage = '请输入正确的手机号');
      return;
    }

    setState(() => _isLoading = true);
    _errorMessage = null;

    try {
      final client = ApiClient();
      await client.post('/api/v1/auth/sms/send', data: {'phone': phone});
      setState(() {
        _codeSent = true;
        _isLoading = false;
        _countdown = 60;
      });
      _startCountdown();
    } catch (error) {
      final unconfigured = smsServiceUnconfigured(error);
      setState(() {
        _smsUnavailable = unconfigured;
        _errorMessage = unconfigured ? smsUnconfiguredGuide : smsSendError(error);
        _isLoading = false;
      });
    }
  }

  void _startCountdown() {
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted) return false;
      setState(() => _countdown--);
      return _countdown > 0;
    });
  }

  /// 短信验证码登录
  Future<void> _smsLogin() async {
    final phone = _phoneController.text.trim();
    final code = _codeController.text.trim();
    if (phone.length < 11 || code.isEmpty) {
      setState(() => _errorMessage = '请填写手机号和验证码');
      return;
    }

    setState(() => _isLoading = true);
    _errorMessage = null;

    // 验证码由后端校验（/api/v1/auth/sms/verify：5 分钟有效、最多试 5 次），
    // 通过后返回的就是这个手机号对应的账号——同一个手机号每次登录都是同一个人。
    try {
      final client = ApiClient();
      final response = await client.post(
        '/api/v1/auth/sms/verify',
        data: {'phone': phone, 'code': code},
      );
      final data = response.data as Map<String, dynamic>;
      _handleLoginSuccess(data, phone: phone);
    } catch (_) {
      setState(() {
        _errorMessage = '验证码错误或已过期';
        _isLoading = false;
      });
    }
  }

  /// 邮箱密码登录。短信通道未开通时，这是登录页给出的备用入口。
  Future<void> _emailLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    if (!email.contains('@')) {
      setState(() => _errorMessage = '请输入正确的邮箱地址');
      return;
    }
    if (password.isEmpty) {
      setState(() => _errorMessage = '请输入密码');
      return;
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final client = ApiClient();
      final response = await client.post(
        '/api/v1/auth/login',
        data: {'email': email, 'password': password},
      );
      _handleLoginSuccess(response.data);
    } catch (_) {
      setState(() {
        _errorMessage = '邮箱或密码错误';
        _isLoading = false;
      });
    }
  }

  /// 密码登录
  Future<void> _passwordLogin() async {
    final phone = _phoneController.text.trim();
    final password = _passwordController.text.trim();
    if (phone.isEmpty || password.isEmpty) {
      setState(() => _errorMessage = '请填写手机号和密码');
      return;
    }

    setState(() => _isLoading = true);
    _errorMessage = null;

    try {
      final client = ApiClient();
      final response = await client.post(
        '/api/v1/auth/login',
        data: {'phone': phone, 'password': password},
      );
      final data = response.data as Map<String, dynamic>;
      _handleLoginSuccess(data);
    } catch (_) {
      setState(() {
        _errorMessage = '登录失败，请检查手机号和密码';
        _isLoading = false;
      });
    }
  }

  /// 游客登录
  Future<void> _guestLogin() async {
    setState(() => _isLoading = true);
    try {
      final client = ApiClient();
      final response = await client.post(
        '/api/v1/auth/guest-login',
        data: {'device_id': 'mobile_${DateTime.now().millisecondsSinceEpoch}'},
      );
      final data = response.data as Map<String, dynamic>;
      _handleLoginSuccess(data);
    } catch (_) {
      setState(() {
        _errorMessage = '游客登录失败，请稍后重试';
        _isLoading = false;
      });
    }
  }

  /// Apple 登录
  Future<void> _appleLogin() async {
    setState(() => _isLoading = true);
    _errorMessage = null;

    try {
      // 调用 Apple Sign-In
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );

      if (credential.identityToken == null) {
        setState(() {
          _errorMessage = 'Apple 登录失败: 未获取到身份令牌';
          _isLoading = false;
        });
        return;
      }

      // 构造用户名 (仅首次登录时有)
      String? displayName;
      if (credential.givenName != null || credential.familyName != null) {
        displayName =
            '${credential.givenName ?? ''} ${credential.familyName ?? ''}'
                .trim();
      }

      // 发送到后端验证
      final client = ApiClient();
      final response = await client.post(
        '/api/v1/auth/apple/login',
        data: {
          'identity_token': credential.identityToken,
          'authorization_code': credential.authorizationCode,
          'name': displayName,
          'email': credential.email,
          'platform': 'ios',
        },
      );

      final data = response.data as Map<String, dynamic>;
      _handleLoginSuccess(data);
    } on SignInWithAppleException {
      setState(() {
        _errorMessage = 'Apple 登录取消或失败';
        _isLoading = false;
      });
    } catch (_) {
      setState(() {
        _errorMessage = 'Apple 登录失败，请稍后重试';
        _isLoading = false;
      });
    }
  }

  /// 微信登录（预留）
  Future<void> _wechatLogin() async {
    setState(() => _isLoading = true);
    // TODO: 接入微信SDK
    setState(() => _isLoading = false);
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('微信登录即将开放')));
    }
  }

  void _handleLoginSuccess(dynamic raw, {String? phone}) async {
    final data = asStringKeyMap(raw);
    // 登录页必须读取后端 access_token，再交给统一会话写入。
    if (data['access_token'] is String) {
      data['access_token'] = (data['access_token'] as String).trim();
    }
    final token = await persistLoginSession(data, phone: phone);
    if (token != null && mounted) {
      ProviderScope.containerOf(context).read(authSessionProvider).markLoggedIn();
    }
    // 保存手机号到本地
    if (phone != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_phone', phone);
      // 尝试同步手机号到后端 profile
      try {
        final client = ApiClient();
        await client.post('/api/v1/user/profile', data: {'phone': phone});
      } catch (_) {}
    }
    if (!mounted) return;
    final prefs = await SharedPreferences.getInstance();
    final resume = await resumeProfileAfterLogin(ApiClient());
    if (!mounted) return;
    final openSetup = shouldOpenProfileSetup(
      resume,
      localComplete: prefs.getBool('profile_completed') ?? false,
    );
    if (openSetup) {
      context.go('/profile-setup');
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: ShunshiSpacing.pagePadding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 60),

              // Logo / 品牌
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: AppColors.primary(context).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Center(
                        child: Text('🌿', style: TextStyle(fontSize: 36)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text('顺时', style: ShunshiTextStyles.greeting.copyWith(color: AppColors.textPrimary(context))),
                    const SizedBox(height: 4),
                    Text('跟着节气，把日子过得舒服一点', style: ShunshiTextStyles.bodySecondary.copyWith(color: AppColors.textSecondary(context))),
                  ],
                ),
              ),

              const SizedBox(height: 48),

              // 错误提示
              if (_errorMessage != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.error(context).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(
                      ShunshiSpacing.radiusMedium,
                    ),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: ShunshiTextStyles.caption.copyWith(
                      color: AppColors.error(context),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],

              if (_smsUnavailable) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('login-switch-email'),
                    onPressed: () {
                      setState(() {
                        _mode = _LoginMode.email;
                        _errorMessage = smsUnconfiguredGuide;
                      });
                    },
                    child: const Text('改用邮箱密码登录'),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // 手机号 / 邮箱输入框
              if (_mode == _LoginMode.email)
                _buildInputField(
                  controller: _emailController,
                  hint: '邮箱地址',
                  prefix: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                )
              else
                _buildInputField(
                  controller: _phoneController,
                  hint: '手机号',
                  prefix: Icons.phone_android_outlined,
                  keyboardType: TextInputType.phone,
                ),
              const SizedBox(height: 16),

              // 验证码 or 密码
              if (_mode == _LoginMode.sms) ...[
                Row(
                  children: [
                    Expanded(
                      child: _buildInputField(
                        controller: _codeController,
                        hint: '验证码',
                        prefix: Icons.shield_outlined,
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      height: 52,
                      child: TextButton(
                        onPressed: _codeSent && _countdown > 0
                            ? null
                            : _sendCode,
                        child: Text(
                          _codeSent && _countdown > 0
                              ? '${_countdown}s'
                              : '获取验证码',
                          style: ShunshiTextStyles.buttonSmall.copyWith(
                            color: _codeSent && _countdown > 0
                                ? AppColors.textTertiary(context)
                                : AppColors.primary(context),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                _buildInputField(
                  controller: _passwordController,
                  hint: '密码',
                  prefix: Icons.lock_outline,
                  obscureText: true,
                ),
              ],

              const SizedBox(height: 8),

              // 切换登录方式
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 4,
                  children: [
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _mode = _LoginMode.sms;
                          _errorMessage = null;
                        });
                      },
                      child: Text(
                        '验证码登录',
                        style: ShunshiTextStyles.caption.copyWith(
                          color: AppColors.primary(context),
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('login-email-mode'),
                      onPressed: () {
                        setState(() {
                          _mode = _LoginMode.email;
                          _errorMessage = null;
                        });
                      },
                      child: Text(
                        '邮箱登录',
                        style: ShunshiTextStyles.caption.copyWith(
                          color: AppColors.primary(context),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _mode = _LoginMode.password;
                          _errorMessage = null;
                        });
                      },
                      child: Text(
                        '手机密码登录',
                        style: ShunshiTextStyles.caption.copyWith(
                          color: AppColors.primary(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 登录按钮
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading
                      ? null
                      : (_mode == _LoginMode.sms
                          ? _smsLogin
                          : (_mode == _LoginMode.email ? _emailLogin : _passwordLogin)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary(context),
                    foregroundColor: AppColors.onPrimary(context),
                    disabledBackgroundColor: AppColors.primary(context).withValues(
                      alpha: 0.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        ShunshiSpacing.radiusMedium,
                      ),
                    ),
                    elevation: 0,
                  ),
                  child: _isLoading
                      ? SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.onPrimary(context),
                          ),
                        )
                      : Text('登录', style: ShunshiTextStyles.button.copyWith(color: AppColors.onPrimary(context))),
                ),
              ),

              const SizedBox(height: 12),

              // 注册入口
              Center(
                child: TextButton(
                  onPressed: () => context.push('/register'),
                  child: Text(
                    '还没有账号？立即注册',
                    style: ShunshiTextStyles.caption.copyWith(
                      color: AppColors.primary(context),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 40),

              // 分割线
              Row(
                children: [
                  Expanded(child: Divider(color: AppColors.divider(context))),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      '其他登录方式',
                      style: ShunshiTextStyles.caption.copyWith(
                        color: AppColors.textTertiary(context),
                      ),
                    ),
                  ),
                  Expanded(child: Divider(color: AppColors.divider(context))),
                ],
              ),

              const SizedBox(height: 28),

              // 第三方登录: Apple + 微信
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildAppleSignInButton(),
                  if (kWechatLoginEnabled) ...[
                    const SizedBox(width: 32),
                    _buildSocialButton(
                      icon: Icons.chat_bubble,
                      label: '微信',
                      color: const Color(0xFF07C160),
                      onTap: _wechatLogin,
                    ),
                  ],
                  const SizedBox(width: 32),
                  _buildSocialButton(
                    icon: Icons.explore_outlined,
                    label: '体验模式',
                    color: AppColors.primary(context),
                    onTap: _guestLogin,
                  ),
                ],
              ),

              const SizedBox(height: 40),

              // 免登录体验
              Center(
                child: TextButton(
                  onPressed: () => _guestLogin(),
                  child: Text(
                    '免登录直接体验 →',
                    style: ShunshiTextStyles.caption.copyWith(
                      color: AppColors.primary(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hint,
    required IconData prefix,
    TextInputType? keyboardType,
    bool obscureText = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF3A3A37) : AppColors.surfaceContainerLow(context),
        borderRadius: BorderRadius.circular(ShunshiSpacing.radiusMedium),
        border: Border.all(
          color: isDark ? const Color(0xFF5A5A55) : AppColors.border(context),
        ),
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        style: ShunshiTextStyles.body.copyWith(
          fontSize: 15,
          color: isDark ? const Color(0xFFE8E6E1) : null,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: ShunshiTextStyles.caption.copyWith(
            color: isDark ? const Color(0xFF9C9C96) : AppColors.textTertiary(context),
          ),
          prefixIcon: Icon(
            prefix,
            color: isDark ? const Color(0xFF9C9C96) : AppColors.textTertiary(context),
            size: 20,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        ),
      ),
    );
  }

  Widget _buildSocialButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 8),
          Text(label, style: ShunshiTextStyles.caption.copyWith(color: AppColors.textSecondary(context))),
        ],
      ),
    );
  }

  /// Apple Sign-In 按钮 (使用 Apple 官方风格)
  Widget _buildAppleSignInButton() {
    // iOS: 使用原生 Apple Sign-In 按钮
    return GestureDetector(
      onTap: _isLoading ? null : _appleLogin,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.85),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.apple, color: Colors.white, size: 28),
          ),
          const SizedBox(height: 8),
          Text('Apple', style: ShunshiTextStyles.caption.copyWith(color: AppColors.textSecondary(context))),
        ],
      ),
    );
  }
}

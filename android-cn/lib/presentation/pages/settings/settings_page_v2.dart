/// 设置页 — 参考UI _3（升级版）
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../home/elder_home_text.dart';
import '../../../design_system/theme.dart';
import '../../../data/services/notification_service.dart';
import '../../../data/storage/local_session.dart';
import '../../account/account_surface.dart';
import '../../account/auth_session.dart';
import '../../account/settings_account.dart';
import '../../widgets/cn_back_button.dart';

class SettingsPageV2 extends StatefulWidget {
  const SettingsPageV2({super.key, this.loadAccount, this.loadPersonalization, this.savePersonalization});

  /// Defaults to the account record, entitlement status, and solar-term table.
  final Future<AccountSurface> Function()? loadAccount;

  /// 读「个性化推荐」开关。测试可以换成假的，避免请求网络。
  final Future<bool> Function()? loadPersonalization;

  /// 保存开关。关闭后首页卡片应和没开个性化时一样。
  final Future<void> Function(bool enabled)? savePersonalization;

  @override
  State<SettingsPageV2> createState() => _SettingsPageV2State();
}

class _SettingsPageV2State extends State<SettingsPageV2> {
  bool _solarReminder = true;
  bool _shichenReminder = true;
  bool _checkinReminder = false;
  bool _elderMode = false;
  bool _personalization = true;
  bool _savingPersonalization = false;
  AccountSurface _account = const AccountSurface(name: '未登录', membership: '未登录', seasonText: '');
  bool _loggedIn = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _solarReminder = prefs.getBool('solar_reminder') ?? true;
        _shichenReminder = prefs.getBool('shichen_reminder') ?? true;
        _checkinReminder = prefs.getBool('checkin_reminder') ?? false;
        _elderMode = prefs.getBool('elder_mode') ?? false;
        _loggedIn = (prefs.getString('auth_token') ?? '').isNotEmpty ||
            (prefs.getBool('is_logged_in') ?? false);
      });
    }
    try {
      final local = await loadLocalSettingsAccount(membershipPending: true);
      if (mounted) {
        setState(() {
          _account = local;
          _loggedIn = local.name != '未登录';
        });
      }
    } catch (_) {}
    final accountFuture = (widget.loadAccount ?? loadSettingsAccount)();
    final personalizationFuture = widget.loadPersonalization?.call();
    try {
      final account = await accountFuture;
      if (mounted) {
        setState(() {
          _account = account;
          _loggedIn = account.name != '未登录';
        });
      }
    } catch (_) {
      try {
        final local = await loadLocalSettingsAccount();
        if (mounted) {
          setState(() {
            _account = local;
            _loggedIn = local.name != '未登录';
          });
        }
      } catch (_) {}
    }
    if (personalizationFuture != null) {
      try {
        final on = await personalizationFuture;
        if (mounted) setState(() => _personalization = on);
      } catch (_) {}
    }
  }

  Future<void> _savePref(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
    if (value && key == 'shichen_reminder') NotificationService().askForPermissionInContext();
  }

  Future<void> _setPersonalization(bool value) async {
    if (_savingPersonalization) return;
    final previous = _personalization;
    setState(() {
      _personalization = value;
      _savingPersonalization = true;
    });
    try {
      await widget.savePersonalization?.call(value);
      if (mounted) setState(() => _savingPersonalization = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _personalization = previous;
        _savingPersonalization = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('没能保存设置，请稍后再试')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? ShunShiColors.darkBackground : ShunShiColors.background;
    final cardColor = isDark ? ShunShiColors.darkSurface : ShunShiColors.surface;
    final textPrimary = isDark ? ShunShiColors.darkTextPrimary : ShunShiColors.textPrimary;
    final textTertiary = isDark ? ShunShiColors.darkTextTertiary : ShunShiColors.textTertiary;
    final primaryColor = isDark ? ShunShiColors.darkPrimary : ShunShiColors.primary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        leading: CnBackButton(
            icon: Icon(Icons.arrow_back, color: textPrimary),
            onPressed: () => context.pop()),
        title: Text('设置',
            style: TextStyle(
                fontFamily: ShunShiTypography.serifFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: textPrimary)),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        children: [
          // ── 用户信息卡 ──
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: isDark ? [] : ShunShiShadows.sm,
            ),
            child: Row(children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [ShunShiColors.primary, ShunShiColors.primaryLight],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: const Icon(Icons.person, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(_account.name,
                      key: const Key('settings-account-name'),
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          fontFamily: ShunShiTypography.serifFamily,
                          color: textPrimary)),
                  const SizedBox(height: 2),
                  Text(_account.membership,
                      key: const Key('settings-account-membership'),
                      style: TextStyle(fontSize: 12, color: textTertiary)),
                  if (_account.seasonText.isNotEmpty)
                    Text(_account.seasonText,
                        key: const Key('settings-account-season'),
                        style: TextStyle(fontSize: 12, color: textTertiary)),
                ]),
              ),
              Icon(Icons.chevron_right, color: textTertiary, size: 20),
            ]),
          ),
          const SizedBox(height: 24),

          // ── 分组标题：账号与安全 ──
          _buildSectionTitle('账号与安全', isDark),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: isDark ? [] : ShunShiShadows.sm,
            ),
            child: Column(children: [
              _buildNavTile(context, Icons.shield_outlined, '账号与数据',
                  const [Color(0xFF5C6BC0), Color(0xFF7986CB)],
                  onTap: () => context.push('/privacy')),
              _buildDivider(isDark),
              _buildNavTile(context, Icons.lock_outline, '隐私政策',
                  const [Color(0xFF4DB6AC), Color(0xFF80CBC4)],
                  onTap: () => context.push('/privacy-policy')),
            ]),
          ),
          const SizedBox(height: 24),

          // ── 分组标题：推荐 ──
          _buildSectionTitle('推荐', isDark),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: isDark ? [] : ShunShiShadows.sm,
            ),
            child: _buildSwitchTile(
              context,
              '个性化推荐',
              '关掉之后，首页不再按你的目标、时段、体质和地区来挑，只留当天的节气和假期提示。',
              Icons.tune,
              _personalization,
              _setPersonalization,
              toggleKey: const Key('settings-personalization'),
            ),
          ),
          const SizedBox(height: 24),

          // ── 分组标题：消息推送 ──
          _buildSectionTitle('消息推送', isDark),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: isDark ? [] : ShunShiShadows.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSwitchTile(context, '节气提醒', '跟随二十四节气，提示当天作息',
                    Icons.eco, _solarReminder, (v) {
                  setState(() => _solarReminder = v);
                  _savePref('solar_reminder', v);
                }),
                const SizedBox(height: 8),
                _buildSwitchTile(context, '时辰提醒', '按中医十二时辰定时提醒',
                    Icons.schedule, _shichenReminder, (v) {
                  setState(() => _shichenReminder = v);
                  _savePref('shichen_reminder', v);
                }),
                const SizedBox(height: 8),
                _buildSwitchTile(context, '打卡提醒', '提醒完成当天的小行动',
                    Icons.done_all, _checkinReminder, (v) {
                  setState(() => _checkinReminder = v);
                  _savePref('checkin_reminder', v);
                }),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // ── 分组标题：显示与辅助 ──
          _buildSectionTitle('显示与辅助', isDark),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: isDark ? [] : ShunShiShadows.sm,
            ),
            child: Column(children: [
              _buildSwitchTile(context, '老年人模式', '字体放大到两倍，核心页面保持完整显示',
                  Icons.family_restroom, _elderMode, (v) {
                setState(() => _elderMode = v); ElderModeState.set(v);
                _savePref('elder_mode', v);
              }),
              if (_elderMode)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '预览效果：字号会像这样放大，页面也会更简洁\n今日节气提示',
                      style: TextStyle(
                        fontSize: 20,
                        color: primaryColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 24),

          // ── 分组标题：其他 ──
          _buildSectionTitle('其他', isDark),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: isDark ? [] : ShunShiShadows.sm,
            ),
            child: Column(children: [
              _buildNavTile(context, Icons.data_usage_rounded, '套餐与用量',
                  const [Color(0xFF90A4AE), Color(0xFFB0BEC5)],
                  onTap: () => context.push('/plan-usage')),
              _buildDivider(isDark),
              _buildNavTile(context, Icons.cleaning_services_outlined, '清除缓存',
                  const [Color(0xFF90A4AE), Color(0xFFB0BEC5)],
                  onTap: () {
                    PaintingBinding.instance.imageCache.clear();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('已清除图片缓存')),
                    );
                  }),
              _buildDivider(isDark),
              _buildNavTile(context, Icons.info_outline, '关于暖时禾',
                  const [Color(0xFF90A4AE), Color(0xFFB0BEC5)],
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('版本 1.0.0',
                    style: TextStyle(fontSize: 13, color: textTertiary)),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right,
                    color: textTertiary, size: 18),
              ]), onTap: () => context.push('/about')),
            ]),
          ),
          const SizedBox(height: 32),

          // ── 退出登录 ──
          Center(
            child: GestureDetector(
              onTap: () async {
                await endLocalSession();
                if (!context.mounted) return;
                ProviderScope.containerOf(context).read(authSessionProvider).markLoggedOut();
                context.go('/login');
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: ShunShiColors.error.withValues(alpha: 0.3)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(_loggedIn ? '退出登录' : '登录',
                    style: TextStyle(
                      fontSize: 15,
                      color: ShunShiColors.error,
                      fontWeight: FontWeight.w500,
                    )),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Center(
              child: Text('暖时禾 · 节气作息陪伴',
                  style: TextStyle(
                      fontSize: 10,
                      color: textTertiary,
                      letterSpacing: 1))),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  /// 分组标题 — 小号大写 + 间距
  Widget _buildSectionTitle(String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
          color: isDark
              ? ShunShiColors.darkTextTertiary
              : ShunShiColors.textTertiary,
        ),
      ),
    );
  }

  /// 导航列表项 — 渐变图标 + 右箭头
  Widget _buildNavTile(BuildContext context, IconData icon, String title,
      List<Color> gradientColors,
      {Widget? trailing, VoidCallback? onTap}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? ShunShiColors.darkTextPrimary : ShunShiColors.textPrimary;
    final textTertiary =
        isDark ? ShunShiColors.darkTextTertiary : ShunShiColors.textTertiary;
    return Material(
      color: Colors.transparent,
      child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: gradientColors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Icon(icon, size: 17, color: Colors.white),
      ),
      title: Text(title,
          style: TextStyle(fontSize: 15, color: textPrimary)),
      trailing: trailing ??
          Icon(Icons.chevron_right, color: textTertiary, size: 20),
      onTap: onTap ?? () {},
    ),
    );
  }

  /// 自定义墨绿 toggle 开关项
  Widget _buildSwitchTile(BuildContext context, String title, String subtitle,
      IconData icon, bool value, ValueChanged<bool> onChanged, {Key? toggleKey}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? ShunShiColors.darkTextPrimary : ShunShiColors.textPrimary;
    final textTertiary =
        isDark ? ShunShiColors.darkTextTertiary : ShunShiColors.textTertiary;
    final primaryColor = isDark ? ShunShiColors.darkPrimary : ShunShiColors.primary;

    return Row(
      children: [
        // 图标
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: primaryColor.withValues(alpha: 0.1),
          ),
          child: Icon(icon, size: 17, color: primaryColor),
        ),
        const SizedBox(width: 12),
        // 标题 + 副标题
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: textPrimary)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: TextStyle(fontSize: 11, color: textTertiary)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        // 自定义墨绿 toggle
        GestureDetector(
          key: toggleKey,
          onTap: () => onChanged(!value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            width: 46,
            height: 26,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              color: value
                  ? ShunShiColors.primary
                  : (isDark
                      ? ShunShiColors.darkSurfaceContainerLowest
                      : ShunShiColors.surfaceContainerLow),
              boxShadow: value
                  ? [
                      BoxShadow(
                        color: ShunShiColors.primary.withValues(alpha: 0.3),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : [],
            ),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 22,
                height: 22,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDivider(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Divider(
        height: 1,
        color: isDark ? ShunShiColors.darkBorderGhost : ShunShiColors.borderGhost,
      ),
    );
  }
}

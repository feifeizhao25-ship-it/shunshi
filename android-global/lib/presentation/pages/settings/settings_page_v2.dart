/// Settings页 — 参考UI _3
library;

import 'package:flutter/material.dart';
import '../../../design_system/app_colors.dart';
import '../../../core/theme/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../design_system/theme.dart';
import '../../../data/services/notification_service.dart';

class SettingsPageV2 extends StatefulWidget {
  const SettingsPageV2({super.key});

  @override
  State<SettingsPageV2> createState() => _SettingsPageV2State();
}

class _SettingsPageV2State extends State<SettingsPageV2> {
  bool _solarReminder = true;
  bool _shichenReminder = true;
  bool _checkinReminder = false;
  bool _elderMode = false;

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
    });
    }
  }

  Future<void> _savePref(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
    if (value && key == 'shichen_reminder') NotificationService().askForPermissionInContext();
  }
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? ShunShiColors.darkBackground : AppColors.background(context),
      appBar: AppBar(
        backgroundColor: isDark ? ShunShiColors.darkBackground : AppColors.background(context),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.pop()),
        title: Text(AppLocalizations.of(context).get('settings_title'), style: TextStyle(fontFamily: ShunShiTypography.serifFamily, fontSize: 18, fontWeight: FontWeight.w600)),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        children: [
          // 用户信息
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.surface(context), borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Container(width: 48, height: 48, decoration: BoxDecoration(
                shape: BoxShape.circle, color: ShunShiColors.primaryContainer,
              ), child: Icon(Icons.person, color: AppColors.primary(context))),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(AppLocalizations.of(context).get('settings_cloud_zen'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
                // was a hard-coded 'Account: shunshi_2024' (made-up id that also overflowed at large text)
                Text('Account details are on the Profile tab', style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
              ])),
            ]),
          ),
          const SizedBox(height: 16),

          // Account Security
          _buildSectionCard([
            _buildNavTile(Icons.shield, 'Account Security'),
            _buildNavTile(Icons.lock, 'Privacy'),
          ]),
          const SizedBox(height: 16),

          // Push Notifications
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.surface(context), borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppLocalizations.of(context).get('settings_push_notifications'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
                const SizedBox(height: 12),
                _buildSwitchTile('Solar Reminder', 'Follow the 24 Solar Terms for Wellness Tips', Icons.eco, _solarReminder, (v) { setState(() => _solarReminder = v); _savePref('solar_reminder', v); }),
                _buildSwitchTile('Daily rhythm reminders', 'Gentle reminders through the day', Icons.schedule, _shichenReminder, (v) { setState(() => _shichenReminder = v); _savePref('shichen_reminder', v); }),
                _buildSwitchTile('Check-in Reminders', 'Daily wellness task reminders', Icons.done_all, _checkinReminder, (v) { setState(() => _checkinReminder = v); _savePref('checkin_reminder', v); }),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 老year人模式
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.surface(context), borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              SwitchListTile(
                value: _elderMode,
                onChanged: (v) { setState(() => _elderMode = v); _savePref('elder_mode', v); },
                title: Row(children: [
                  Icon(Icons.family_restroom, color: AppColors.primary(context), size: 20),
                  const SizedBox(width: 8),
                  Text(AppLocalizations.of(context).get('settings_senior_mode'), style: TextStyle(fontSize: 15, color: AppColors.textPrimary(context))),
                ]),
                subtitle: Text(AppLocalizations.of(context).get('settings_senior_desc'), style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
                activeThumbColor: AppColors.primary(context),
              ),
              if (_elderMode) Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.primary(context).withOpacity(0.06), borderRadius: BorderRadius.circular(10)),
                  child: Text('Preview: Currently Yin (3-5) · Lung Active\nEarly morning breathing training', style: TextStyle(fontSize: 18, color: AppColors.primary(context), fontWeight: FontWeight.w500)),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 16),

          _buildSectionCard([
            ListTile(
              key: const Key('settings-plan-usage'),
              leading: Icon(Icons.data_usage_rounded, color: Theme.of(context).colorScheme.primary, size: 20),
              title: Text('Plan & usage', style: const TextStyle(fontSize: 15)),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => context.push('/plan-usage'),
            ),
            ListTile(
              key: const Key('settings-culture'),
              leading: Icon(Icons.public_rounded, color: Theme.of(context).colorScheme.primary, size: 20),
              title: const Text('Culture & units', style: TextStyle(fontSize: 15)),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => context.push('/culture-settings'),
            ),
          ]),
          const SizedBox(height: 16),

          // Clear Cache + About
          _buildSectionCard([
            ListTile(
              leading: Icon(Icons.cleaning_services, color: AppColors.primary(context), size: 20),
              title: Text(AppLocalizations.of(context).get('settings_clear_cache'), style: TextStyle(fontSize: 15, color: AppColors.textPrimary(context))),
              trailing: Text('124.5 MB', style: TextStyle(fontSize: 13, color: AppColors.textTertiary(context))),
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Cache cleared')),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.info_outline, color: AppColors.primary(context), size: 20),
              title: Text('About SEASONS', style: TextStyle(fontSize: 15, color: AppColors.textPrimary(context))),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('Version 2.4.0', style: TextStyle(fontSize: 13, color: AppColors.textTertiary(context))),
                const Icon(Icons.chevron_right, color: ShunShiColors.textTertiary, size: 18),
              ]),
              onTap: () => context.push('/about'),
            ),
          ]),
          const SizedBox(height: 24),

          // Sign Out
          Center(
            child: GestureDetector(
              onTap: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.remove('auth_token');
                await prefs.remove('user_info');
                await prefs.remove('is_logged_in');
                await prefs.remove('subscription');
                await prefs.remove('refresh_token');
                await prefs.remove('is_subscribed');
                await prefs.remove('subscription_plan');
                if (!mounted) return;
                context.go('/login');
              },
              child: Text('Sign Out', style: TextStyle(fontSize: 15, color: Colors.red[400])),
            ),
          ),
          const SizedBox(height: 16),
          Center(child: Text('DESIGNED BY SHUNSHI · SEASONSWellness', style: TextStyle(fontSize: 10, color: AppColors.textTertiary(context), letterSpacing: 1))),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildSectionCard(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(color: AppColors.surface(context), borderRadius: BorderRadius.circular(16)),
      child: Column(children: children),
    );
  }

  Widget _buildNavTile(IconData icon, String title, {String? route}) {
    return ListTile(
      leading: Icon(icon, color: AppColors.primary(context), size: 20),
      title: Text(title, style: TextStyle(fontSize: 15, color: AppColors.textPrimary(context))),
      trailing: Icon(Icons.chevron_right, color: AppColors.textTertiary(context), size: 18),
      onTap: () {
        if (route != null) {
          context.push(route);
        }
      },
    );
  }

  Widget _buildSwitchTile(String title, String subtitle, IconData icon, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      value: value, onChanged: onChanged,
      title: Row(children: [
        Icon(icon, color: AppColors.primary(context), size: 18),
        const SizedBox(width: 8),
        Flexible(child: Text(title, style: TextStyle(fontSize: 14, color: AppColors.textPrimary(context)))),
      ]),
      subtitle: Text(subtitle, style: TextStyle(fontSize: 11, color: AppColors.textTertiary(context))),
      activeThumbColor: AppColors.primary(context),
      contentPadding: EdgeInsets.zero,
    );
  }
}

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/solar_term/next_solar_term.dart';
import 'notification_service.dart';

/// 节气切换提醒：下个节气前 1 天 9:00 发本地通知。
/// 开关与通知设置页的「节气提醒」共用同一偏好键，默认开启。
class SolarTermReminderService {
  SolarTermReminderService({NotificationService? notifications})
      : _notifications = notifications ?? NotificationService();

  final NotificationService _notifications;

  /// 通知设置页「节气提醒」开关的偏好键，默认开启。
  static const enabledKey = 'notify_jieqi';

  /// 最近一次已排程提醒的目标节气日期（yyyy-MM-dd），便于排查重。
  static const scheduledTermKey = 'solar_term_reminder_term';

  /// 节气提醒的通知 id。
  static const notificationId = 9001;

  static const payload = '/solar';

  static const title = '节气提醒';

  /// 开关切换时调用：开启则排程下个节气提醒，关闭则取消已排程的提醒。
  Future<SolarTermReminderResult> save({required bool enabled}) async {
    final prefs = await SharedPreferences.getInstance();
    if (!enabled) {
      await prefs.setBool(enabledKey, false);
      await _notifications.cancel(notificationId);
      return const SolarTermReminderResult(enabled: false);
    }
    await _notifications.init();
    final granted = await _notifications.requestPermission();
    if (!granted) {
      await prefs.setBool(enabledKey, false);
      await _notifications.cancel(notificationId);
      return const SolarTermReminderResult(
        enabled: false,
        message: '未开启通知权限，节气提醒暂未开启。可在系统设置中开启后重试。',
      );
    }
    await prefs.setBool(enabledKey, true);
    await _scheduleNext();
    return const SolarTermReminderResult(enabled: true);
  }

  /// 启动时调用：仅当开关开启时重排下个节气提醒，不弹出系统权限框。
  Future<void> restoreIfEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(enabledKey) ?? true) {
      await _scheduleNext();
    }
  }

  /// 取消已排程的节气提醒。
  Future<void> cancel() async {
    await _notifications.cancel(notificationId);
  }

  Future<void> _scheduleNext() async {
    final reminder = nextSolarTermReminder();
    if (reminder == null) return;
    await _notifications.cancel(notificationId);
    await _notifications.schedule(
      id: notificationId,
      title: title,
      body: '明天是${reminder.term.name}，暖时禾已为你备好当季养生小建议。',
      scheduledTime: reminder.remindAt,
      payload: payload,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(scheduledTermKey, reminder.term.date);
  }
}

/// 节气提醒开关的保存结果：最终生效的开关状态与需要提示用户的文案。
class SolarTermReminderResult {
  const SolarTermReminderResult({required this.enabled, this.message});

  final bool enabled;
  final String? message;
}

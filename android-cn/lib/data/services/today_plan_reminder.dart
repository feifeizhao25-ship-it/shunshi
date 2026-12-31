import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notification_service.dart';

/// 「今日小计划」本地提醒。可开关、可自选时间；夜间免打扰时段会收到白天。
class TodayPlanReminder {
  TodayPlanReminder({NotificationService? notifications})
      : _notifications = notifications ?? NotificationService();

  final NotificationService _notifications;

  static const enabledKey = 'notify_today_plan';
  static const hourKey = 'notify_today_plan_hour';
  static const minuteKey = 'notify_today_plan_minute';
  static const notificationId = 1101;
  static const payload = '/solar';
  static const defaultHour = 8;
  static const defaultMinute = 0;

  static const title = '今日小计划';
  static const body = '跟着节气过日子。今天可以先完成一件轻松的小事，打开暖时禾看看。';

  static TimeOfDay clampQuietHours(TimeOfDay time) {
    if (time.hour >= 22) return const TimeOfDay(hour: 21, minute: 30);
    if (time.hour < 7) return const TimeOfDay(hour: 7, minute: 0);
    return time;
  }

  static bool isQuietHour(TimeOfDay time) => time.hour >= 22 || time.hour < 7;

  Future<TodayPlanReminderState> load() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(enabledKey) ?? false;
    final hour = prefs.getInt(hourKey) ?? defaultHour;
    final minute = prefs.getInt(minuteKey) ?? defaultMinute;
    return TodayPlanReminderState(
      enabled: enabled,
      time: TimeOfDay(hour: hour, minute: minute),
    );
  }

  Future<TodayPlanReminderResult> save({
    required bool enabled,
    required TimeOfDay time,
  }) async {
    final clamped = clampQuietHours(time);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(hourKey, clamped.hour);
    await prefs.setInt(minuteKey, clamped.minute);

    if (!enabled) {
      await prefs.setBool(enabledKey, false);
      await _notifications.cancel(notificationId);
      return TodayPlanReminderResult(enabled: false, time: clamped, permissionGranted: true);
    }

    await _notifications.init();
    final granted = await _notifications.requestPermission();
    if (!granted) {
      await prefs.setBool(enabledKey, false);
      await _notifications.cancel(notificationId);
      return TodayPlanReminderResult(
        enabled: false,
        time: clamped,
        permissionGranted: false,
        message: '系统通知未开启，今日小计划提醒暂时不会送达。你可以稍后在系统设置里打开通知。',
      );
    }

    await prefs.setBool(enabledKey, true);
    await _notifications.scheduleDailyReminder(
      id: notificationId,
      title: title,
      body: body,
      hour: clamped.hour,
      minute: clamped.minute,
      payload: payload,
    );
    final quietShifted = isQuietHour(time);
    return TodayPlanReminderResult(
      enabled: true,
      time: clamped,
      permissionGranted: true,
      message: quietShifted ? '夜间属于免打扰时段，提醒已改到白天 ${clamped.hour.toString().padLeft(2, '0')}:${clamped.minute.toString().padLeft(2, '0')}。' : null,
    );
  }

  /// 启动时只恢复已开启的提醒，不再次弹出系统权限框。
  Future<void> restoreIfEnabled() async {
    final state = await load();
    if (!state.enabled) return;
    await _notifications.init();
    final clamped = clampQuietHours(state.time);
    await _notifications.scheduleDailyReminder(
      id: notificationId,
      title: title,
      body: body,
      hour: clamped.hour,
      minute: clamped.minute,
      payload: payload,
    );
  }
}

class TodayPlanReminderState {
  const TodayPlanReminderState({required this.enabled, required this.time});
  final bool enabled;
  final TimeOfDay time;
}

class TodayPlanReminderResult {
  const TodayPlanReminderResult({
    required this.enabled,
    required this.time,
    required this.permissionGranted,
    this.message,
  });

  final bool enabled;
  final TimeOfDay time;
  final bool permissionGranted;
  final String? message;
}

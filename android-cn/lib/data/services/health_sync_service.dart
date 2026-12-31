import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 健康数据同步（只读）。
///
/// 数据来源：iOS 为 Apple Health（HealthKit），Android 为 Health Connect。
/// 仅在用户主动授权后读取当日步数与昨夜睡眠时长；数据只保存在本机，
/// 不上传、不写入健康应用。未授权时不调用任何读取接口。
class HealthSyncData {
  const HealthSyncData({
    required this.date,
    required this.steps,
    this.sleepMinutes,
    this.syncedAt,
  });

  /// 当日 0 点。
  final DateTime date;

  /// 当日步数。
  final int steps;

  /// 昨夜睡眠时长（分钟），无数据时为 null。
  final int? sleepMinutes;

  /// 本次同步时间。
  final DateTime? syncedAt;

  String get stepsText => '$steps 步';

  String get sleepText => formatSleepMinutes(sleepMinutes);
}

/// 把睡眠分钟数格式化为中文展示文案。
String formatSleepMinutes(int? minutes) {
  if (minutes == null) return '暂无数据';
  if (minutes <= 0) return '0分钟';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours <= 0) return '$rest分钟';
  return '$hours小时$rest分钟';
}

/// 对健康数据点列表中的睡眠时长求和（单位：分钟）。
///
/// 无睡眠记录时返回 null，便于界面区分“0 分钟”与“暂无数据”。
int? sumSleepMinutes(List<HealthDataPoint> points) {
  var total = 0.0;
  var found = false;
  for (final point in points) {
    final value = point.value;
    if (value is NumericHealthValue) {
      total += value.numericValue;
      found = true;
    }
  }
  return found ? total.round() : null;
}

class HealthSyncService {
  HealthSyncService({Health? health, SharedPreferences? prefs})
      : _health = health ?? Health(),
        _prefsOverride = prefs;

  final Health _health;
  final SharedPreferences? _prefsOverride;
  bool _configured = false;

  static const List<HealthDataType> _types = <HealthDataType>[
    HealthDataType.STEPS,
    HealthDataType.SLEEP_ASLEEP,
  ];

  static const String _authorizedKey = 'health_sync_authorized';
  static const String _dateKey = 'health_sync_date';
  static const String _stepsKey = 'health_sync_steps';
  static const String _sleepKey = 'health_sync_sleep_minutes';
  static const String _updatedAtKey = 'health_sync_updated_at';

  Future<SharedPreferences> _prefs() async =>
      _prefsOverride ?? await SharedPreferences.getInstance();

  Future<void> _ensureConfigured() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  /// 是否已获得健康数据读取授权（本机记录）。
  Future<bool> get isAuthorized async {
    final prefs = await _prefs();
    return prefs.getBool(_authorizedKey) ?? false;
  }

  /// 请求只读授权：步数与睡眠。返回用户是否授权。
  ///
  /// 任何平台异常都会被捕获并返回 false，不向外抛错、不崩溃。
  Future<bool> requestAuthorization() async {
    try {
      await _ensureConfigured();
      final granted = await _health.requestAuthorization(
        _types,
        permissions: const <HealthDataAccess>[
          HealthDataAccess.READ,
          HealthDataAccess.READ,
        ],
      );
      final prefs = await _prefs();
      await prefs.setBool(_authorizedKey, granted);
      return granted;
    } catch (e) {
      debugPrint('健康数据授权失败：$e');
      return false;
    }
  }

  /// 读取当日步数与昨夜睡眠，并把结果缓存到本机。
  ///
  /// 未授权、设备不支持或读取失败时返回 null。
  Future<HealthSyncData?> fetchToday({DateTime? now}) async {
    final current = now ?? DateTime.now();
    final dayStart = DateTime(current.year, current.month, current.day);
    try {
      if (!await isAuthorized) return null;
      await _ensureConfigured();
      final steps =
          await _health.getTotalStepsInInterval(dayStart, current) ?? 0;
      final sleepPoints = await _health.getHealthDataFromTypes(
        types: const <HealthDataType>[HealthDataType.SLEEP_ASLEEP],
        startTime: dayStart.subtract(const Duration(hours: 12)),
        endTime: current,
      );
      final data = HealthSyncData(
        date: dayStart,
        steps: steps,
        sleepMinutes: sumSleepMinutes(sleepPoints),
        syncedAt: current,
      );
      await saveToCache(data);
      return data;
    } catch (e) {
      debugPrint('健康数据读取失败：$e');
      return null;
    }
  }

  /// 把同步结果缓存到本机（供个人页展示）。
  Future<void> saveToCache(HealthSyncData data) async {
    final prefs = await _prefs();
    await prefs.setString(_dateKey, _formatDate(data.date));
    await prefs.setInt(_stepsKey, data.steps);
    if (data.sleepMinutes == null) {
      await prefs.remove(_sleepKey);
    } else {
      await prefs.setInt(_sleepKey, data.sleepMinutes!);
    }
    await prefs.setInt(
      _updatedAtKey,
      (data.syncedAt ?? DateTime.now()).millisecondsSinceEpoch,
    );
  }

  /// 读取本机缓存的最近一次同步结果；当日以外的数据视为过期返回 null。
  Future<HealthSyncData?> loadCached({DateTime? now}) async {
    final prefs = await _prefs();
    final dateText = prefs.getString(_dateKey);
    if (dateText == null) return null;
    final current = now ?? DateTime.now();
    if (dateText != _formatDate(current)) return null;
    final updatedAt = prefs.getInt(_updatedAtKey);
    return HealthSyncData(
      date: DateTime.parse(dateText),
      steps: prefs.getInt(_stepsKey) ?? 0,
      sleepMinutes: prefs.getInt(_sleepKey),
      syncedAt: updatedAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(updatedAt),
    );
  }

  /// 只清本机缓存，不撤销系统健康授权。退出登录或切换账号时调用。
  Future<void> clearLocalCache() async {
    final prefs = await _prefs();
    await prefs.remove(_authorizedKey);
    await prefs.remove(_dateKey);
    await prefs.remove(_stepsKey);
    await prefs.remove(_sleepKey);
    await prefs.remove(_updatedAtKey);
  }

  /// 断开授权并清除本机缓存（不删除健康应用中的原始数据）。
  Future<void> disconnect() async {
    try {
      await _ensureConfigured();
      await _health.revokePermissions();
    } catch (e) {
      debugPrint('健康数据断开失败：$e');
    }
    final prefs = await _prefs();
    await prefs.remove(_authorizedKey);
    await prefs.remove(_dateKey);
    await prefs.remove(_stepsKey);
    await prefs.remove(_sleepKey);
    await prefs.remove(_updatedAtKey);
  }

  static String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

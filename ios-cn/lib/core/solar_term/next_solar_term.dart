// 下个节气与节气提醒时间的纯函数（不依赖插件，便于单元测试）。

import 'solar_term_table.dart';

/// 下一个节气：第一个日期晚于 [from] 当天的节气。
/// [from] 默认为北京时间现在；当天本身是节气时，返回再下个节气。
SolarTermDate? nextSolarTerm({DateTime? from}) {
  final now = from ?? beijingNow();
  final today = DateTime(now.year, now.month, now.day);
  for (final term in kSolarTermTable) {
    if (DateTime.parse(term.date).isAfter(today)) return term;
  }
  return null;
}

/// 一次节气提醒：目标节气与提醒时间。
class SolarTermReminder {
  const SolarTermReminder({required this.term, required this.remindAt});

  /// 目标节气。
  final SolarTermDate term;

  /// 提醒时间：目标节气前 1 天 9:00。
  final DateTime remindAt;
}

/// 下个节气前 1 天 9:00 的提醒；若该时间已过，顺延到再下个节气。
/// 节气表覆盖范围之外返回 null。
SolarTermReminder? nextSolarTermReminder({DateTime? from}) {
  final now = from ?? beijingNow();
  final today = DateTime(now.year, now.month, now.day);
  for (final term in kSolarTermTable) {
    final termDate = DateTime.parse(term.date);
    if (!termDate.isAfter(today)) continue;
    final remindAt =
        DateTime(termDate.year, termDate.month, termDate.day - 1, 9);
    if (remindAt.isAfter(now)) {
      return SolarTermReminder(term: term, remindAt: remindAt);
    }
  }
  return null;
}

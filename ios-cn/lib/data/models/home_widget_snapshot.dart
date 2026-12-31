/// 桌面小组件快照。只读取现有计划/打卡字段，后续升级线 A 若补充今日事项可从同一适配入口接入。
class HomeWidgetSnapshot {
  const HomeWidgetSnapshot({
    required this.solarTerm,
    required this.daysToNext,
    required this.todayOneThing,
    required this.streakDays,
    required this.streakLabel,
    required this.empty,
    required this.emptyHint,
    required this.deepLink,
    required this.date,
    this.nextTerm = '',
    this.todayChecked = false,
  });

  final String solarTerm;
  final String nextTerm;
  final int daysToNext;
  final String todayOneThing;
  final int streakDays;
  final String streakLabel;
  final bool empty;
  final String emptyHint;
  final String deepLink;
  final String date;
  final bool todayChecked;

  static const emptyToday = '打开暖时禾，看看今天的一件小事。';
  static const emptyStreak = '还没有连续记录。打开暖时禾，记下今天的一件小事。';

  factory HomeWidgetSnapshot.unsigned({String solarTerm = '', String date = ''}) {
    return HomeWidgetSnapshot(
      solarTerm: solarTerm.isEmpty ? '暖时禾' : solarTerm,
      daysToNext: 0,
      todayOneThing: emptyToday,
      streakDays: 0,
      streakLabel: '登录后显示你自己的连续记录',
      empty: true,
      emptyHint: '登录并打开暖时禾后，小组件会显示你自己的节气陪伴，不会展示示例记录。',
      deepLink: '/solar',
      date: date,
    );
  }

  factory HomeWidgetSnapshot.fromApi(Map<String, dynamic> data) {
    return HomeWidgetSnapshot(
      solarTerm: data['solar_term']?.toString() ?? '',
      nextTerm: data['next_term']?.toString() ?? '',
      daysToNext: (data['days_to_next'] as num?)?.toInt() ?? 0,
      todayOneThing: data['today_one_thing']?.toString() ?? emptyToday,
      streakDays: (data['streak_days'] as num?)?.toInt() ?? 0,
      streakLabel: data['streak_label']?.toString() ?? emptyStreak,
      empty: data['empty'] == true,
      emptyHint: data['empty_hint']?.toString() ?? '',
      deepLink: data['deep_link']?.toString() ?? '/solar',
      date: data['date']?.toString() ?? '',
      todayChecked: data['today_checked'] == true,
    );
  }

  /// 从现有七日计划与回看卡组装快照，不依赖回看卡新增字段。
  factory HomeWidgetSnapshot.fromPlan({
    required Map<String, dynamic>? plan,
    required List<String> checkinDates,
    required String today,
    required bool signedIn,
  }) {
    if (!signedIn || plan == null) {
      return HomeWidgetSnapshot.unsigned(
        solarTerm: plan?['term']?.toString() ?? '',
        date: today,
      );
    }
    final days = (plan['days'] as List?)?.whereType<Map>().toList() ?? const [];
    final first = days.isEmpty ? const <String, dynamic>{} : Map<String, dynamic>.from(days.first);
    final window = plan['window'] is Map ? Map<String, dynamic>.from(plan['window'] as Map) : const <String, dynamic>{};
    final focus = (first['focus'] ?? first['checkin_prompt'] ?? '').toString().trim();
    final checked = plan['today_checked'] == true || checkinDates.contains(today);
    final streak = consecutiveStreak(checkinDates, today);
    final oneThing = focus.isEmpty
        ? emptyToday
        : (checked ? '今天已记下：$focus' : focus);
    return HomeWidgetSnapshot(
      solarTerm: plan['term']?.toString() ?? '',
      nextTerm: window['next_name']?.toString() ?? '',
      daysToNext: ((window['days_remaining'] as num?)?.toInt() ?? 0) + 1,
      todayOneThing: oneThing,
      streakDays: streak,
      streakLabel: streak > 0 ? '已连续记下 $streak 天' : emptyStreak,
      empty: streak <= 0,
      emptyHint: streak <= 0 ? emptyStreak : '',
      deepLink: '/solar',
      date: today,
      todayChecked: checked,
    );
  }

  Map<String, dynamic> toBridgeMap() => {
        'solar_term': solarTerm,
        'next_term': nextTerm,
        'days_to_next': daysToNext,
        'today_one_thing': todayOneThing,
        'streak_days': streakDays,
        'streak_label': streakLabel,
        'empty': empty,
        'empty_hint': emptyHint,
        'deep_link': deepLink,
        'date': date,
        'today_checked': todayChecked,
      };

  static int consecutiveStreak(List<String> dates, String today) {
    final parsedToday = DateTime.tryParse(today);
    if (parsedToday == null) return 0;
    final days = dates.map(DateTime.tryParse).whereType<DateTime>().map((d) => DateTime(d.year, d.month, d.day)).toSet();
    if (days.isEmpty) return 0;
    var cursor = DateTime(parsedToday.year, parsedToday.month, parsedToday.day);
    if (!days.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    if (!days.contains(cursor)) return 0;
    var streak = 0;
    while (days.contains(cursor)) {
      streak += 1;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }
}

/// 六维画像：城市、作息、关心、饮食禁忌、家庭角色、时段。
/// 只记下用户自己选的，不推断体质，也不编没选过的项。
class Portrait {
  const Portrait({
    this.city = '',
    this.schedule = '',
    this.concerns = const [],
    this.diet = '',
    this.familyRole = '',
    this.timeSlot = '',
  });

  final String city;
  final String schedule;
  final List<String> concerns;
  final String diet;
  final String familyRole;
  final String timeSlot;

  static const schedules = ['早睡早起', '晚睡', '轮班', '久坐'];
  static const concernsChoices = ['睡眠', '饮食', '走动', '情绪'];
  static const diets = ['没有特别禁忌', '素食', '清真', '不吃辛辣'];
  static const roles = ['照顾自己', '照顾长辈', '照顾孩子'];
  static const slots = ['早晨', '中午', '傍晚', '夜里'];

  Portrait copyWith({
    String? city,
    String? schedule,
    List<String>? concerns,
    String? diet,
    String? familyRole,
    String? timeSlot,
  }) {
    return Portrait(
      city: city ?? this.city,
      schedule: schedule ?? this.schedule,
      concerns: concerns ?? this.concerns,
      diet: diet ?? this.diet,
      familyRole: familyRole ?? this.familyRole,
      timeSlot: timeSlot ?? this.timeSlot,
    );
  }
}

/// 卡片上用的那句。一项都没填，或关掉个性化，就返回空串。
String becauseYouChose(Portrait portrait, {bool personalizationOpen = true}) {
  if (!personalizationOpen) return '';
  final bits = <String>[
    if (portrait.city.trim().isNotEmpty) portrait.city.trim(),
    if (portrait.schedule.isNotEmpty) portrait.schedule,
    ...portrait.concerns.where((item) => item.trim().isNotEmpty),
    if (portrait.diet.isNotEmpty) portrait.diet,
    if (portrait.familyRole.isNotEmpty) portrait.familyRole,
    if (portrait.timeSlot.isNotEmpty) portrait.timeSlot,
  ];
  if (bits.isEmpty) return '';
  return '因为你选了${bits.join('、')}';
}

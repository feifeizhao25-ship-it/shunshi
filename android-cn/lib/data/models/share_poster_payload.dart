import 'family_relation.dart';

/// 分享海报数据。默认脱敏，只保留可发给家人的摘要。
class SharePosterPayload {
  const SharePosterPayload({
    required this.kind,
    required this.title,
    required this.term,
    required this.summary,
    required this.lines,
    required this.disclaimer,
    required this.shareText,
    this.subtitle = '',
    this.brand = '暖时禾',
    this.aiLabel = '',
    this.privacyNote = '海报默认脱敏，只展示节气与记录摘要，不含私密健康明细。',
    this.desensitized = true,
    this.illustrationKey = '',
  });

  final String kind;
  final String brand;
  final String title;
  final String term;
  final String subtitle;
  final String summary;
  final List<String> lines;
  final String disclaimer;
  final String shareText;
  final String aiLabel;
  final String privacyNote;
  final bool desensitized;
  final String illustrationKey;

  factory SharePosterPayload.fromReview({
    Map<String, dynamic>? review,
    Map<String, dynamic>? shareCard,
  }) {
    final poster = shareCard?['poster'] is Map
        ? Map<String, dynamic>.from(shareCard!['poster'] as Map)
        : (review?['poster'] is Map ? Map<String, dynamic>.from(review!['poster'] as Map) : null);
    if (poster != null) return SharePosterPayload.fromApi(poster, fallbackText: shareCard?['text']?.toString() ?? review?['share_text']?.toString() ?? '');
    final term = review?['term']?.toString() ?? shareCard?['term']?.toString() ?? '';
    final count = (review?['checkin_count'] as num?)?.toInt() ?? 0;
    final empty = review?['checkin_empty'] == true || count <= 0;
    final summary = empty
        ? '这个$term还没有节气打卡记录。海报只统计真正记下的日子，不会补写示例。'
        : '这个$term，记下了 $count 天。';
    final disclaimer = review?['disclaimer']?.toString() ?? shareCard?['disclaimer']?.toString() ?? '以上内容仅供日常生活参考，不构成医疗诊断。';
    return SharePosterPayload(
      kind: 'solar_review',
      title: review?['share_title']?.toString() ?? shareCard?['title']?.toString() ?? '$term回看卡',
      term: term,
      summary: summary,
      lines: empty ? const ['打开暖时禾，记下今天的一件小事。'] : ['真实打卡 $count 天'],
      disclaimer: disclaimer,
      shareText: '我在暖时禾记下了「$term」的生活陪伴。$summary这是跟着节气过日子的自我管理记录，仅供家人看看近况。$disclaimer',
      aiLabel: review?['ai_generated'] == true ? '【本内容由 AI 生成】' : '',
      illustrationKey: term,
    );
  }

  factory SharePosterPayload.fromFamilyCare(Map<String, dynamic> care) {
    if (care['poster'] is Map) {
      return SharePosterPayload.fromApi(Map<String, dynamic>.from(care['poster'] as Map), fallbackText: '');
    }
    final term = care['term']?.toString() ?? '';
    final relation = familyRelationLabel(care['relation']);
    final subtitle = '给$relation的日常关怀';
    final summary = term.isEmpty
        ? '日常关怀摘要，只展示节气与作息安排，不含私密健康明细。'
        : '$term里的日常关怀摘要，只展示节气与作息安排，不含私密健康明细。';
    return SharePosterPayload(
      kind: 'family_care',
      title: '$term节气关怀',
      term: term,
      subtitle: subtitle,
      summary: summary,
      lines: const [
        '把作息和饭桌安排得从容一些。',
        '具体饮食、作息和禁忌仍以这位家人自己的习惯为准。',
      ],
      disclaimer: care['disclaimer']?.toString() ?? '以上内容仅供日常生活参考，不构成医疗诊断。',
      shareText: '我在暖时禾记下了一份$term节气关怀。$subtitle。以上内容仅供日常生活参考，不构成医疗诊断。',
      aiLabel: care['ai_generated'] == true ? '【本内容由 AI 生成】' : '',
    );
  }

  factory SharePosterPayload.fromApi(Map<String, dynamic> data, {required String fallbackText}) {
    final lines = (data['lines'] as List?)?.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList() ?? const <String>[];
    return SharePosterPayload(
      kind: data['kind']?.toString() ?? 'solar_review',
      brand: data['brand']?.toString() ?? '暖时禾',
      title: data['title']?.toString() ?? '暖时禾海报',
      term: data['term']?.toString() ?? '',
      subtitle: data['subtitle']?.toString() ?? '',
      summary: data['summary']?.toString() ?? '',
      lines: lines,
      disclaimer: data['disclaimer']?.toString() ?? '以上内容仅供日常生活参考，不构成医疗诊断。',
      shareText: data['share_text']?.toString() ?? fallbackText,
      aiLabel: data['ai_label']?.toString() ?? '',
      privacyNote: data['privacy_note']?.toString() ?? '海报默认脱敏，只展示节气与记录摘要，不含私密健康明细。',
      desensitized: data['desensitized'] != false,
      illustrationKey: data['illustration_key']?.toString() ?? data['term']?.toString() ?? '',
    );
  }
}

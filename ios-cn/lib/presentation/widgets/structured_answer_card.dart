/// 暖时禾 Figma 编排级结构化回答卡片（杜绝密集纯文本墙，支持容错解析与骨架加载态）。
library;

import 'dart:convert';

import 'package:flutter/material.dart';

class StructuredCardSection {
  const StructuredCardSection({
    required this.icon,
    required this.title,
    required this.bullets,
  });

  final String icon;
  final String title;
  final List<String> bullets;
}

class StructuredCardModel {
  const StructuredCardModel({
    required this.headline,
    required this.summaryTags,
    required this.sections,
    required this.citations,
    required this.disclaimer,
  });

  final String headline;
  final List<String> summaryTags;
  final List<StructuredCardSection> sections;
  final List<String> citations;
  final String disclaimer;

  static const String defaultDisclaimer =
      '以上内容为暖时禾节气养生与生活调理参考，不替代执业医师面诊或医疗诊断。';

  static StructuredCardModel parse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isNotEmpty) {
      final start = trimmed.indexOf('{');
      final end = trimmed.lastIndexOf('}');
      if (start >= 0 && end > start) {
        try {
          final decoded = jsonDecode(trimmed.substring(start, end + 1));
          if (decoded is Map<String, dynamic> && (decoded['headline']?.toString().isNotEmpty ?? false)) {
            final tags = (decoded['summary_tags'] as List?)?.map((e) => e.toString()).take(4).toList() ?? <String>[];
            final secs = <StructuredCardSection>[];
            for (final item in (decoded['sections'] as List? ?? const [])) {
              if (item is Map) {
                secs.add(
                  StructuredCardSection(
                    icon: item['icon']?.toString() ?? 'leaf',
                    title: item['title']?.toString() ?? '调理要点',
                    bullets: (item['bullets'] as List?)?.map((e) => e.toString()).take(5).toList() ?? <String>[],
                  ),
                );
              }
            }
            final cites = (decoded['citations'] as List?)?.map((e) => e.toString()).toList() ?? <String>[];
            return StructuredCardModel(
              headline: decoded['headline'].toString(),
              summaryTags: tags,
              sections: secs,
              citations: cites,
              disclaimer: decoded['disclaimer']?.toString() ?? defaultDisclaimer,
            );
          }
        } catch (_) {
          // 容错降级为结构化分段卡片
        }
      }
    }
    final lines = trimmed
        .split('\n')
        .map((e) => e.replaceFirst(RegExp(r'^[-*•\s]+'), '').trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final headline = lines.isNotEmpty ? lines.first : '暖时禾节气调理建议';
    final bullets = lines.length > 1 ? lines.sublist(1).take(5).toList() : (lines.isNotEmpty ? lines : ['保持规律作息与温和饮食']);
    return StructuredCardModel(
      headline: headline,
      summaryTags: const ['节气调养', '温和循序'],
      sections: [StructuredCardSection(icon: 'sparkle', title: '今日行动要点', bullets: bullets)],
      citations: const [],
      disclaimer: defaultDisclaimer,
    );
  }
}

class StructuredAnswerCard extends StatelessWidget {
  const StructuredAnswerCard({super.key, required this.model, this.loading = false});

  final StructuredCardModel model;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Container(
        key: const Key('structured-card-skeleton'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFBF9F5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFECE7DD)),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 18, width: 160, child: ColoredBox(color: Color(0xFFEAE4D9))),
            SizedBox(height: 12),
            SizedBox(height: 12, width: double.infinity, child: ColoredBox(color: Color(0xFFF1ECE2))),
            SizedBox(height: 8),
            SizedBox(height: 12, width: 220, child: ColoredBox(color: Color(0xFFF1ECE2))),
          ],
        ),
      );
    }

    return Container(
      key: const Key('structured-answer-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFECE7DD)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            model.headline,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF2F2821)),
          ),
          if (model.summaryTags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: model.summaryTags
                  .map(
                    (tag) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5EFE5),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(tag, style: const TextStyle(fontSize: 12, color: Color(0xFF6B5E50))),
                    ),
                  )
                  .toList(),
            ),
          ],
          for (final sec in model.sections) ...[
            const SizedBox(height: 14),
            Text(sec.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF3E3428))),
            const SizedBox(height: 6),
            for (final bullet in sec.bullets)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $bullet', style: const TextStyle(fontSize: 13.5, height: 1.5, color: Color(0xFF4A4035))),
              ),
          ],
          if (model.citations.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              '参考出处：${model.citations.join(" · ")}',
              style: const TextStyle(fontSize: 12, color: Color(0xFF8C7A65)),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            model.disclaimer,
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF9B8E7E), height: 1.4),
          ),
        ],
      ),
    );
  }
}

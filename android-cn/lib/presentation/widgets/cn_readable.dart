import 'package:flutter/material.dart';

import '../../design_system/theme.dart';

/// 国内版中文正文排版：行高、字距、区块间距。
class CnReadable {
  CnReadable._();

  static const double bodyHeight = 25 / 15;
  static const double titleHeight = 26 / 17;
  static const double letterSpacing = 0;
  static const double sectionGap = 16;
  static const double titleBodyGap = 12;

  static bool hasText(dynamic value) {
    if (value == null) return false;
    if (value is List) {
      return value.any((item) => item.toString().trim().isNotEmpty);
    }
    return value.toString().trim().isNotEmpty;
  }

  static List<String> stringList(dynamic value) {
    if (value is List) {
      return value.map((item) => item.toString().trim()).where((item) => item.isNotEmpty).toList();
    }
    if (value is String && value.trim().isNotEmpty) return [value.trim()];
    return const [];
  }

  static TextStyle body(BuildContext context, {Color? color, double fontSize = 15}) {
    return TextStyle(
      fontFamily: ShunShiTypography.sansFamily,
      fontSize: fontSize < 12 ? 12 : fontSize,
      height: bodyHeight,
      letterSpacing: letterSpacing,
      color: color ?? ShunShiColors.of(context).textSecondaryVal,
    );
  }

  static TextStyle title(BuildContext context, {double fontSize = 17}) {
    return TextStyle(
      fontFamily: ShunShiTypography.sansFamily,
      fontSize: fontSize < 12 ? 12 : fontSize,
      fontWeight: FontWeight.w600,
      height: titleHeight,
      letterSpacing: 0,
      color: ShunShiColors.of(context).textPrimaryVal,
    );
  }
}

/// 长段落用浅色卡片承载，避免文字直接贴在页面背景上。
class CnSectionCard extends StatelessWidget {
  const CnSectionCard({
    super.key,
    required this.title,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 16),
  });

  final String title;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final colors = ShunShiColors.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: CnReadable.sectionGap),
      padding: padding,
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowVal,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.borderGhostVal),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: CnReadable.title(context)),
          const SizedBox(height: CnReadable.titleBodyGap),
          child,
        ],
      ),
    );
  }
}

class CnBodyText extends StatelessWidget {
  const CnBodyText(this.text, {super.key, this.color, this.fontSize = 15});

  final String text;
  final Color? color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: CnReadable.body(context, color: color, fontSize: fontSize));
  }
}

class CnBulletList extends StatelessWidget {
  const CnBulletList({super.key, required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 8, right: 10),
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: ShunShiColors.primary.withValues(alpha: 0.7),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Expanded(child: CnBodyText(items[i])),
            ],
          ),
        ],
      ],
    );
  }
}

class CnNumberedSteps extends StatelessWidget {
  const CnNumberedSteps({super.key, required this.steps});

  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == steps.length - 1 ? 0 : 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: ShunShiColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: ShunShiColors.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: CnBodyText(steps[i], fontSize: 14)),
              ],
            ),
          ),
      ],
    );
  }
}

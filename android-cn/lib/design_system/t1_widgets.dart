import 'package:flutter/material.dart';

import 'theme.dart';
import 't1_tokens.dart';

/// 三层表面：页面底 / 卡片 / 内嵌子卡。
class T1Card extends StatelessWidget {
  const T1Card({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.inset = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsets? padding;
  final EdgeInsets? margin;
  final bool inset;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = inset ? T1Tokens.radiusInset : T1Tokens.cardRadius(context);
    final pad = padding ?? EdgeInsets.all(inset ? 12 : T1Tokens.cardPad(context));
    final box = Container(
      width: double.infinity,
      margin: margin,
      padding: pad,
      decoration: BoxDecoration(
        color: inset
            ? (isDark ? ShunShiColors.darkSurfaceContainerLow : T1Tokens.inset)
            : (isDark ? ShunShiColors.darkSurfaceContainerLowest : T1Tokens.card),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: isDark ? ShunShiColors.darkBorderGhost : T1Tokens.line),
        boxShadow: inset || isDark
            ? const []
            : const [BoxShadow(color: Color(0x0A000000), blurRadius: 10, offset: Offset(0, 2))],
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: box,
      ),
    );
  }
}

class T1IconTile extends StatelessWidget {
  const T1IconTile({
    super.key,
    required this.icon,
    this.color,
    this.wash,
  });

  final IconData icon;
  final Color? color;
  final Color? wash;

  @override
  Widget build(BuildContext context) {
    final size = T1Tokens.iconBox(context);
    final tint = color ?? ShunShiColors.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: wash ?? tint.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(T1Tokens.radiusIcon),
      ),
      child: Icon(icon, size: size * 0.5, color: tint),
    );
  }
}

class T1StatusChip extends StatelessWidget {
  const T1StatusChip({
    super.key,
    required this.label,
    this.tone = T1ChipTone.neutral,
    this.icon,
  });

  final String label;
  final T1ChipTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final type = T1Tokens.typeOf(context);
    final (fg, bg) = switch (tone) {
      T1ChipTone.success => (T1Tokens.success, const Color(0x14047857)),
      T1ChipTone.warning => (T1Tokens.warning, const Color(0x14B45309)),
      T1ChipTone.danger => (T1Tokens.danger, const Color(0x14B91C1C)),
      T1ChipTone.brand => (ShunShiColors.primary, T1Tokens.iconWash),
      T1ChipTone.neutral => (T1Tokens.textSecondary, T1Tokens.inset),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 4),
          ],
          Text(label, style: type.caption(color: fg, weight: FontWeight.w500)),
        ],
      ),
    );
  }
}

enum T1ChipTone { neutral, brand, success, warning, danger }

class T1PageHeader extends StatelessWidget {
  const T1PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = Icons.spa_rounded,
    this.action,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final type = T1Tokens.typeOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.fromLTRB(T1Tokens.pagePad(context), 8, T1Tokens.pagePad(context), 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          T1IconTile(icon: icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: type.h1(color: isDark ? ShunShiColors.darkTextPrimary : T1Tokens.textPrimary, family: ShunShiTypography.sansFamily)),
                if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: type.caption(color: isDark ? ShunShiColors.darkTextSecondary : T1Tokens.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          if (action != null) ...[
            const SizedBox(width: 8),
            action!,
          ],
        ],
      ),
    );
  }
}

class T1KpiItem {
  const T1KpiItem({
    required this.icon,
    required this.value,
    required this.label,
    this.chip,
    this.tone = T1ChipTone.brand,
  });

  final IconData icon;
  final String value;
  final String label;
  final String? chip;
  final T1ChipTone tone;
}

class T1KpiStrip extends StatelessWidget {
  const T1KpiStrip({super.key, required this.items, this.onInfo});

  final List<T1KpiItem> items;
  final VoidCallback? onInfo;

  @override
  Widget build(BuildContext context) {
    final type = T1Tokens.typeOf(context);
    return T1Card(
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: _kpi(context, type, items[i])),
              ],
              if (onInfo != null)
                IconButton(
                  tooltip: '说明',
                  onPressed: onInfo,
                  icon: const Icon(Icons.info_outline_rounded, size: 20, color: T1Tokens.textWeak),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kpi(BuildContext context, T1Type type, T1KpiItem item) {
    return Column(
      children: [
        T1IconTile(icon: item.icon),
        const SizedBox(height: 8),
        Text(item.value, style: type.kpi()),
        const SizedBox(height: 4),
        Text(item.label, style: type.caption(weight: FontWeight.w500, color: T1Tokens.textSecondary)),
        if (item.chip != null) ...[
          const SizedBox(height: 6),
          T1StatusChip(label: item.chip!, tone: item.tone),
        ],
      ],
    );
  }
}

class T1EmptyState extends StatelessWidget {
  const T1EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final type = T1Tokens.typeOf(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            T1IconTile(icon: icon),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: type.h2()),
            const SizedBox(height: 8),
            Text(subtitle, textAlign: TextAlign.center, style: type.body(color: T1Tokens.textSecondary)),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              SizedBox(
                height: T1Tokens.tapMin,
                child: FilledButton(onPressed: onAction, child: Text(actionLabel!)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class T1FoldNote extends StatelessWidget {
  const T1FoldNote({
    super.key,
    required this.summary,
    required this.detail,
    this.initiallyOpen = false,
  });

  final String summary;
  final String detail;
  final bool initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final type = T1Tokens.typeOf(context);
    return T1Card(
      inset: true,
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyOpen,
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          leading: const Icon(Icons.info_outline_rounded, size: 20, color: T1Tokens.textWeak),
          title: Text(summary, style: type.caption(weight: FontWeight.w500, color: T1Tokens.textSecondary)),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: T1Tokens.bodyMaxWidth),
                child: Text(detail, style: type.body(color: T1Tokens.textSecondary)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class T1ComplianceBar extends StatelessWidget {
  const T1ComplianceBar({
    super.key,
    this.text = '内容由人工智能生成，仅供日常参考，不构成医疗诊断。',
    this.onOpen,
  });

  final String text;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final type = T1Tokens.typeOf(context);
    return Material(
      color: const Color(0x14B45309),
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              const Icon(Icons.health_and_safety_outlined, size: 18, color: T1Tokens.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.caption(color: T1Tokens.warning, weight: FontWeight.w500),
                ),
              ),
              if (onOpen != null) const Icon(Icons.chevron_right_rounded, size: 18, color: T1Tokens.warning),
            ],
          ),
        ),
      ),
    );
  }
}

class T1StickyBar extends StatelessWidget {
  const T1StickyBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? ShunShiColors.darkSurface : T1Tokens.card,
      elevation: 0,
      child: SafeArea(
        top: false,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: isDark ? ShunShiColors.darkBorderGhost : T1Tokens.line)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class T1Body extends StatelessWidget {
  const T1Body(this.text, {super.key, this.color, this.maxLines});

  final String text;
  final Color? color;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final type = T1Tokens.typeOf(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: T1Tokens.bodyMaxWidth),
      child: Text(
        text,
        maxLines: maxLines,
        overflow: maxLines == null ? TextOverflow.visible : TextOverflow.ellipsis,
        style: type.body(color: color ?? T1Tokens.textPrimary),
      ),
    );
  }
}

IconData t1IconForEmoji(String? glyph) {
  final e = glyph ?? '';
  if (e.contains('🍵') || e.contains('🫖') || e.contains('茶')) return Icons.emoji_food_beverage_rounded;
  if (e.contains('🍲') || e.contains('🥗') || e.contains('🍜') || e.contains('食')) return Icons.restaurant_rounded;
  if (e.contains('🧘') || e.contains('🏃') || e.contains('动')) return Icons.self_improvement_rounded;
  if (e.contains('😴') || e.contains('🌙') || e.contains('睡')) return Icons.bedtime_rounded;
  if (e.contains('👆') || e.contains('✋') || e.contains('📍')) return Icons.back_hand_rounded;
  if (e.contains('😊') || e.contains('😢') || e.contains('❤') || e.contains('🌿')) return Icons.spa_rounded;
  if (e.contains('☀') || e.contains('🌱') || e.contains('🌸') || e.contains('🍂') || e.contains('❄')) return Icons.eco_rounded;
  if (e.contains('💡') || e.contains('✨')) return Icons.lightbulb_rounded;
  if (e.contains('📋') || e.contains('📝')) return Icons.assignment_rounded;
  if (e.contains('⚠')) return Icons.report_gmailerrorred_rounded;
  return Icons.eco_rounded;
}

class T1GlyphIcon extends StatelessWidget {
  const T1GlyphIcon(this.glyph, {super.key, this.size = 24, this.color});

  final String? glyph;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Icon(t1IconForEmoji(glyph), size: size, color: color ?? ShunShiColors.primary);
  }
}

IconData t1IconForLabel(String label) {
  if (label.contains('饮食') || label.contains('食') || label.contains('粥')) return Icons.restaurant_rounded;
  if (label.contains('茶')) return Icons.emoji_food_beverage_rounded;
  if (label.contains('运动') || label.contains('功法')) return Icons.self_improvement_rounded;
  if (label.contains('睡')) return Icons.bedtime_rounded;
  if (label.contains('穴位') || label.contains('按摩')) return Icons.back_hand_rounded;
  if (label.contains('情') || label.contains('心')) return Icons.favorite_rounded;
  if (label.contains('起居') || label.contains('作息')) return Icons.schedule_rounded;
  if (label.contains('注意') || label.contains('慎')) return Icons.report_gmailerrorred_rounded;
  if (label.contains('冥想')) return Icons.spa_rounded;
  return Icons.eco_rounded;
}

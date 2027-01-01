/// 图文并茂的通用组件：分类封面 + 带插画的列表卡片。
library;

import 'package:flutter/material.dart';
import '../../design_system/theme.dart';

/// 国内版定制国风配图。网页端同步放在 web/images/。
class ShunshiArt {
  static const heroBanner = 'assets/images/wellness/shunshi_hero_banner.jpg';
  static const emptyState = 'assets/images/wellness/shunshi_empty_state.jpg';
  static const libraryCover = 'assets/images/dedicated/category_general_wellness.jpg';
  static const dietCard = 'assets/images/dedicated/category_daily_diet.jpg';
  static const teaCard = 'assets/images/dedicated/category_tea.jpg';
  static const seasonalRecipes = 'assets/images/dedicated/category_seasonal_recipes.jpg';
  static const foodMedicine = 'assets/images/dedicated/category_food_medicine.jpg';
}

class CategoryCover extends StatelessWidget {
  final String asset;
  final IconData icon;
  final String title;
  final String subtitle;
  const CategoryCover({super.key, required this.asset, required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final coverHeight = (constraints.maxWidth * 3 / 4).clamp(168.0, 292.0).toDouble();
          return SizedBox(
            height: coverHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const DecoratedBox(decoration: BoxDecoration(color: ShunShiColors.primaryContainer)),
                Image.asset(asset, fit: BoxFit.cover, alignment: Alignment.center, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0x99000000)],
                      stops: [0.45, 1.0],
                    ),
                  ),
                ),
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 16,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), shape: BoxShape.circle),
                        child: Icon(icon, size: 22, color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: const TextStyle(
                              fontSize: 22, height: 1.25, color: Colors.white, fontWeight: FontWeight.w600,
                              fontFamily: ShunShiTypography.serifFamily,
                              shadows: [Shadow(color: Color(0x66000000), blurRadius: 8)],
                            )),
                            const SizedBox(height: 2),
                            Text(subtitle, style: TextStyle(fontSize: 14, height: 1.4, color: Colors.white.withValues(alpha: 0.92))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// 统一「待审核」角标：放在标题下方，不压在配图上。
class PendingReviewBadge extends StatelessWidget {
  const PendingReviewBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('library-pending-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFFFD54F)),
      ),
      child: const Text('待审核', style: TextStyle(fontSize: 12, color: Color(0xFF8D6E00), fontWeight: FontWeight.w600)),
    );
  }
}

class IllustratedCard extends StatelessWidget {
  final String? asset;
  final IconData fallbackIcon;
  final String title;
  final String desc;
  final String tip;
  final VoidCallback? onTap;
  final bool pendingReview;
  const IllustratedCard({
    super.key,
    required this.asset,
    required this.fallbackIcon,
    required this.title,
    required this.desc,
    this.tip = '',
    this.onTap,
    this.pendingReview = false,
  });

  Widget _placeholder() => Container(
        width: 96,
        height: 72,
        color: ShunShiColors.primary.withValues(alpha: 0.08),
        child: Icon(fallbackIcon, size: 30, color: ShunShiColors.primary),
      );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? ShunShiColors.darkSurface : ShunShiColors.surfaceContainerLowest;
    final titleColor = isDark ? ShunShiColors.darkTextPrimary : ShunShiColors.textPrimary;
    final bodyColor = isDark ? ShunShiColors.darkTextSecondary : ShunShiColors.textSecondary;
    final borderColor = isDark ? ShunShiColors.darkBorder : ShunShiColors.textTertiary.withValues(alpha: 0.14);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: asset == null
                    ? _placeholder()
                    : Image.asset(asset!, width: 96, height: 72, fit: BoxFit.cover, alignment: Alignment.center, errorBuilder: (_, __, ___) => _placeholder()),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(
                      fontSize: 17, height: 1.35, fontWeight: FontWeight.w600, color: titleColor,
                      fontFamily: ShunShiTypography.serifFamily,
                    )),
                    if (pendingReview) ...[
                      const SizedBox(height: 6),
                      const PendingReviewBadge(),
                    ],
                    const SizedBox(height: 4),
                    Text(desc, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, height: 1.55, color: bodyColor)),
                    if (tip.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: ShunShiColors.apricot.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(Icons.tips_and_updates_outlined, size: 16, color: ShunShiColors.secondary),
                            ),
                            const SizedBox(width: 6),
                            Flexible(child: Text(tip,
                                style: TextStyle(fontSize: 14, height: 1.45, color: isDark ? ShunShiColors.darkSecondary : ShunShiColors.secondary))),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 空状态：插画 + 标题 + 说明，替代单行灰字。
class IllustratedEmptyState extends StatelessWidget {
  final String title;
  final String message;
  final String asset;
  final Widget? action;
  const IllustratedEmptyState({
    super.key,
    required this.title,
    required this.message,
    this.asset = ShunshiArt.emptyState,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LayoutBuilder(builder: (context, constraints) {
            final width = constraints.maxWidth.isFinite ? constraints.maxWidth.clamp(220.0, 420.0) : 280.0;
            final height = width * 0.68;
            return ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.asset(asset, width: width, height: height, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => SizedBox(width: width, height: height)),
            );
          }),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: TextStyle(
            fontSize: 18, height: 1.4, fontWeight: FontWeight.w600,
            color: isDark ? ShunShiColors.darkTextPrimary : ShunShiColors.textPrimary,
            fontFamily: ShunShiTypography.serifFamily,
          )),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: TextStyle(
            fontSize: 14, height: 1.6,
            color: isDark ? ShunShiColors.darkTextSecondary : ShunShiColors.textSecondary,
          )),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

/// 文库内容卡片：顶部插画 + 分类标签 + 标题 + 摘要。
class LibraryCard extends StatelessWidget {
  final String asset;
  final String categoryLabel;
  final IconData icon;
  final String title;
  final String desc;
  final VoidCallback? onTap;
  final bool pendingReview;
  const LibraryCard({super.key, required this.asset, required this.categoryLabel, required this.icon, required this.title, required this.desc, this.onTap, this.pendingReview = false});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? ShunShiColors.darkSurface : ShunShiColors.surfaceContainerLowest;
    final titleColor = isDark ? ShunShiColors.darkTextPrimary : ShunShiColors.textPrimary;
    final bodyColor = isDark ? ShunShiColors.darkTextSecondary : ShunShiColors.textSecondary;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: ShunShiColors.textTertiary.withValues(alpha: 0.14)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final imageHeight = (constraints.maxWidth * 3 / 4).clamp(132.0, 280.0).toDouble();
                  return SizedBox(
                    height: imageHeight,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const DecoratedBox(decoration: BoxDecoration(color: ShunShiColors.primaryContainer)),
                        Image.asset(asset, fit: BoxFit.cover, alignment: Alignment.center, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                        Positioned(
                          left: 12,
                          top: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(999)),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(icon, size: 16, color: ShunShiColors.primary),
                              const SizedBox(width: 4),
                              Text(categoryLabel, style: const TextStyle(fontSize: 14, height: 1.2, color: ShunShiColors.primary, fontWeight: FontWeight.w500)),
                            ]),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 17, height: 1.4, fontWeight: FontWeight.w600, color: titleColor, fontFamily: ShunShiTypography.serifFamily)),
                    if (pendingReview) ...[
                      const SizedBox(height: 6),
                      const PendingReviewBadge(),
                    ],
                    if (desc.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(desc, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, height: 1.55, color: bodyColor)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 文库分类 → 中文标签 / 封面
String libraryCategoryLabel(String? c) {
  switch (c) {
    case 'sleep': return '睡眠';
    case 'nutrition': return '饮食';
    case 'movement': return '运动';
    case 'mindfulness': return '静心';
    case 'seasonal': return '节气';
    default: return (c != null && RegExp(r'[一-鿿]').hasMatch(c)) ? c : '养生';
  }
}

String libraryCategoryCover(String? c) {
  switch (c) {
    case 'sleep': return 'assets/images/dedicated/category_sleep_emotion.jpg';
    case 'nutrition': return 'assets/images/dedicated/category_daily_diet.jpg';
    case 'movement': return 'assets/images/dedicated/category_exercise.jpg';
    case 'mindfulness': return 'assets/images/dedicated/category_mindfulness.jpg';
    case 'seasonal': return 'assets/images/dedicated/category_solar_terms.jpg';
    default: return 'assets/images/dedicated/category_general_wellness.jpg';
  }
}

/// 首页节气主视觉：国风横幅 + 高对比文字卡片，宽屏自适应高度。
class HomeHeroBanner extends StatelessWidget {
  final String heading;
  final String principle;
  const HomeHeroBanner({super.key, required this.heading, required this.principle});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? ShunShiColors.darkBackground : ShunShiColors.background;
    return LayoutBuilder(builder: (context, constraints) {
      final height = (constraints.maxWidth * 0.56).clamp(220.0, 340.0);
      return ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const DecoratedBox(decoration: BoxDecoration(color: ShunShiColors.primaryContainer)),
              Image.asset(
                ShunshiArt.heroBanner,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x14000000), Color(0x00000000), Color(0x99000000)],
                    stops: [0.0, 0.42, 1.0],
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: bg.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.10),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        heading,
                        style: ShunShiTypography.caption.copyWith(
                          color: ShunShiColors.secondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        principle,
                        style: ShunShiTypography.serifTitle.copyWith(
                          fontSize: 18,
                          color: isDark ? ShunShiColors.darkTextPrimary : ShunShiColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

/// 页面顶部横幅：整幅水彩图 + 渐变遮罩 + 标题/副标题。
class PageHeroBanner extends StatelessWidget {
  final String asset;
  final String title;
  final String subtitle;
  final double height;
  const PageHeroBanner({super.key, required this.asset, required this.title, required this.subtitle, this.height = 180});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        width: double.infinity,
        // minHeight, not a fixed height: 200% text grows the banner instead of pushing the title out of it.
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bannerHeight = (constraints.maxWidth * 3 / 4).clamp(height, 292.0).toDouble();
            return ConstrainedBox(
              constraints: BoxConstraints(minHeight: bannerHeight),
              child: Stack(alignment: Alignment.bottomLeft, children: [
                const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(color: ShunShiColors.primaryContainer))),
                Positioned.fill(child: Image.asset(asset, fit: BoxFit.cover, alignment: Alignment.center, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
                const Positioned.fill(child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter, end: Alignment.bottomCenter,
                      colors: [Color(0x14000000), Color(0x99000000)], stops: [0.35, 1.0]),
                  ),
                )),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(title, style: const TextStyle(
                      fontSize: 22, height: 1.25, color: Colors.white, fontWeight: FontWeight.w600,
                      fontFamily: ShunShiTypography.serifFamily,
                      shadows: [Shadow(color: Color(0x66000000), blurRadius: 8)])),
                    const SizedBox(height: 2),
                    Text(subtitle, style: TextStyle(fontSize: 14, height: 1.4, color: Colors.white.withValues(alpha: 0.92))),
                  ]),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }
}

/// 圆形徽章图；未解锁时置灰。
class BadgeImage extends StatelessWidget {
  final String asset;
  final bool unlocked;
  final double size;
  const BadgeImage({super.key, required this.asset, required this.unlocked, this.size = 72});

  static const _gray = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 0.55, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final img = ClipOval(
      child: Image.asset(asset, width: size, height: size, fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => SizedBox(width: size, height: size)),
    );
    return SizedBox(
      width: size, height: size,
      child: unlocked ? img : ColorFiltered(colorFilter: _gray, child: img),
    );
  }
}

/// 图文权益卡：左侧 64px 水彩图，右侧标题 + 说明。
class ImageBenefitTile extends StatelessWidget {
  final String asset;
  final String title;
  final String desc;
  const ImageBenefitTile({super.key, required this.asset, required this.title, required this.desc});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(color: ShunShiColors.surface, borderRadius: BorderRadius.circular(14)),
      clipBehavior: Clip.antiAlias,
      child: Row(children: [
        Image.asset(asset, width: 84, height: 84, fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox(width: 84, height: 84)),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ShunShiColors.textPrimary)),
              const SizedBox(height: 3),
              Text(desc, style: TextStyle(fontSize: 13.5, height: 1.5, color: ShunShiColors.textSecondary)),
            ]),
          ),
        ),
        const SizedBox(width: 12),
      ]),
    );
  }
}

/// 简易柱状图：values 取 0..max，labels 为底部标注。
class MiniBarChart extends StatelessWidget {
  final List<double> values;
  final List<String> labels;
  final double max;
  final double height;
  const MiniBarChart({super.key, required this.values, required this.labels, this.max = 5, this.height = 96});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      // the label row grows with the text scale (200% type overflowed the old fixed height + 24)
      height: height + 8 + 18 * (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Container(
                  width: 18,
                  height: (values[i] / max).clamp(0.04, 1.0) * height,
                  decoration: BoxDecoration(
                    color: ShunShiColors.primary.withValues(alpha: 0.25 + 0.6 * (values[i] / max).clamp(0.0, 1.0)),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 6),
                Text(labels[i], style: TextStyle(fontSize: 12, color: ShunShiColors.textTertiary)),
              ]),
            ),
        ],
      ),
    );
  }
}

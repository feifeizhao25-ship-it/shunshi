/// 养生馆首页 — V2 渐变卡片网格 + 今日养生横幅 + 入场动画
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../data/network/api_client.dart';
import '../../../design_system/theme.dart';
import '../../../design_system/t1_tokens.dart';
import '../../../design_system/t1_widgets.dart';
import '../../../core/solar_term/solar_term_table.dart';
import '../library/shunshi_reference_library.dart';
import '../../widgets/status_bar_area.dart';

// ── 卡片数据模型 ──
class _WellnessCategory {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color> lightGradient;
  final List<Color> darkGradient;
  final String route;
  final String? backgroundImage; // AI-generated image asset

  const _WellnessCategory({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.lightGradient,
    required this.darkGradient,
    required this.route,
    this.backgroundImage,
  });
}

class WellnessHomePage extends StatefulWidget {
  const WellnessHomePage({super.key});

  @override
  State<WellnessHomePage> createState() => _WellnessHomePageState();
}

class _WellnessHomePageState extends State<WellnessHomePage>
    with TickerProviderStateMixin {
  late final AnimationController _staggerController;
  late final List<Animation<double>> _scaleAnimations;
  late final List<Animation<double>> _fadeAnimations;
  late final Animation<double> _bannerFade;

  final _api = ApiClient();
  String _bannerTitle = '午时养心，宜静坐调息';
  String _bannerDesc = '心经当令，适合闭目养神 15 分钟，配合深呼吸舒缓心火。';
  String _bannerTag = currentSolarTermName() ?? '今日建议';
  IconData _bannerIcon = Icons.self_improvement_rounded;
  bool _bannerReady = false; // 接口没返回今天的建议前不显示横幅，避免显示和当前时间不符的默认文案

  static const _categories = [
    _WellnessCategory(
      icon: Icons.health_and_safety_outlined,
      title: '体质调养',
      subtitle: '辨体质养生',
      lightGradient: [Color(0xFF3F6B4F), Color(0xFF5C8A6B)],
      darkGradient: [Color(0xFF24402F), Color(0xFF345640)],
      route: '/constitution',
      backgroundImage: 'assets/images/dedicated/category_constitution.jpg',
    ),
    _WellnessCategory(
      icon: Icons.rice_bowl_rounded,
      title: '饮食调养',
      subtitle: '应季而食',
      lightGradient: [Color(0xFF2D5A3D), Color(0xFF3E7A55)],
      darkGradient: [Color(0xFF1A3D2A), Color(0xFF2A4D3A)],
      route: '/wellness-category/food_therapy',
      backgroundImage: 'assets/images/food_therapy.jpg',
    ),
    _WellnessCategory(
      icon: Icons.photo_camera_outlined,
      title: '拍照识食材',
      subtitle: '一拍知食性',
      lightGradient: [Color(0xFF8A5A3B), Color(0xFFB07A52)],
      darkGradient: [Color(0xFF523624), Color(0xFF6A4730)],
      route: '/ingredient-scan',
      backgroundImage: 'assets/images/dedicated/category_food_medicine.jpg',
    ),
    _WellnessCategory(
      icon: Icons.self_improvement_rounded,
      title: '运动养生',
      subtitle: '动静相宜',
      lightGradient: [Color(0xFF4A7A9B), Color(0xFF6B8FAD)],
      darkGradient: [Color(0xFF2A4A5B), Color(0xFF3A5A6B)],
      route: '/wellness-category/exercise',
      backgroundImage: 'assets/images/exercise.jpg',
    ),
    _WellnessCategory(
      icon: Icons.emoji_food_beverage_rounded,
      title: '茶饮推荐',
      subtitle: '温润养人',
      lightGradient: [Color(0xFF8B6D3F), Color(0xFFB8935A)],
      darkGradient: [Color(0xFF5A4528), Color(0xFF6A5538)],
      route: '/wellness-category/tea',
      backgroundImage: 'assets/images/tea.jpg',
    ),
    _WellnessCategory(
      icon: Icons.back_hand_rounded,
      title: '穴位按摩',
      subtitle: '通经活络',
      lightGradient: [Color(0xFF6B5A8D), Color(0xFF8B7AAD)],
      darkGradient: [Color(0xFF3A3250), Color(0xFF4A4260)],
      route: '/wellness-category/acupressure',
      backgroundImage: 'assets/images/acupressure.jpg',
    ),
    _WellnessCategory(
      icon: Icons.spa_rounded,
      title: '冥想放松',
      subtitle: '静心凝神',
      lightGradient: [Color(0xFF3B5998), Color(0xFF5A7ABF)],
      darkGradient: [Color(0xFF25365A), Color(0xFF35466A)],
      route: '/meditation',
      backgroundImage: 'assets/images/meditation.jpg',
    ),
    _WellnessCategory(
      icon: Icons.bedtime_rounded,
      title: '睡眠改善',
      subtitle: '安神助眠',
      lightGradient: [Color(0xFF7A6B5A), Color(0xFF9E9080)],
      darkGradient: [Color(0xFF4A4035), Color(0xFF5A5045)],
      route: '/wellness-category/sleep',
      backgroundImage: 'assets/images/sleep.jpg',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _staggerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _scaleAnimations = List.generate(_categories.length, (i) {
      final start = i * 0.08;
      return Tween<double>(begin: 0.85, end: 1.0).animate(
        CurvedAnimation(
          parent: _staggerController,
          curve: Interval(start, start + 0.3, curve: Curves.easeOutBack),
        ),
      );
    });

    _fadeAnimations = List.generate(_categories.length, (i) {
      final start = i * 0.08;
      return Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
          parent: _staggerController,
          curve: Interval(start, start + 0.35, curve: Curves.easeOut),
        ),
      );
    });

    _bannerFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _staggerController,
        curve: const Interval(0.0, 0.4, curve: Curves.easeOut),
      ),
    );

    _staggerController.forward();
    _loadDailyAdvice();
  }

  @override
  void dispose() {
    _staggerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? ShunShiColors.darkBackground : ShunShiColors.background;

    return Scaffold(
      backgroundColor: bg,
      body: StatusBarArea(child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            // ── TopAppBar ──
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ShunShiColors.surfaceVariant,
                        border: Border.all(
                          color: ShunShiColors.textTertiary.withValues(alpha: 0.1),
                        ),
                      ),
                      child: const Icon(
                        Icons.person,
                        size: 20,
                        color: ShunShiColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      '养生馆',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0,
                        color: ShunShiColors.primary,
                        fontFamily: ShunShiTypography.serifFamily,
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => context.push('/notifications'),
                      child: const Icon(
                        Icons.notifications_outlined,
                        size: 22,
                        color: ShunShiColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              height: 1,
              color: ShunShiColors.surfaceContainerLow,
              margin: const EdgeInsets.symmetric(horizontal: 20),
            ),

            // ── Content ──
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
              child: Column(
                children: [
                  // ── 搜索栏 ──
                  Container(
                    decoration: BoxDecoration(
                      color: ShunShiColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: TextField(
                      readOnly: true,
                      onTap: () => context.push('/search'),
                      decoration: const InputDecoration(
                        hintText: '搜索日常安排、节气食谱...',
                        hintStyle: TextStyle(
                          color: ShunShiColors.textTertiary,
                          fontSize: 14,
                        ),
                        prefixIcon: Icon(
                          Icons.search,
                          color: ShunShiColors.textTertiary,
                          size: 22,
                        ),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),

                  // ── 今日养生建议横幅 ──
                  if (_bannerReady) ...[
                    FadeTransition(
                      opacity: _bannerFade,
                      child: _buildDailyTipBanner(isDark),
                    ),
                    const SizedBox(height: 32),
                  ],

                  // ── 4×2 渐变卡片网格：8 个入口两行排满，消除底部不对称留白，与 iOS 端一致 ──
                  GridView.builder(
                    key: const Key('wellness-hall-grid'),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      mainAxisSpacing: T1Tokens.cardGap(context),
                      crossAxisSpacing: T1Tokens.cardGap(context),
                      childAspectRatio: 0.70,
                    ),
                    itemCount: _categories.length,
                    itemBuilder: (context, index) {
                      return _buildAnimatedCard(
                        index: index,
                        category: _categories[index],
                        isDark: isDark,
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  ShunshiReferenceLibraryTile(onTap: () => context.push('/reference-library')),
                  const SizedBox(height: 16),
                  const _WellnessShortcutRow(),
                  const SizedBox(height: 36),

                  // ── 精选编辑 ──
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 48,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: ShunShiColors.apricot,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                '时令精选',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: ShunShiTypography.sansFamily,
                                  color: ShunShiColors.primary,
                                  letterSpacing: 0,
                                ),
                              ),
                              Text(
                                '按当前节气',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: ShunShiColors.secondary,
                                  letterSpacing: 0,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // 3 Editor Cards
                      _editorCard(
                        tag: currentSolarTermName() ?? '时令',
                        title: '时令食谱：当下吃什么',
                        desc: '按节气整理的食材与做法，点开能看到每一道的用料和步骤。',
                        image: 'assets/images/wellness/seasonal_food.jpg',
                        route: '/wellness-category/food_therapy',
                      ),
                      const SizedBox(height: 16),
                      _editorCard(
                        tag: '功法',
                        title: '传统功法：八段锦、太极拳等',
                        desc: '动作舒缓的传统功法，附每次练习的时长和注意事项。',
                        image: 'assets/images/wellness/seasonal_exercise.jpg',
                        route: '/wellness-category/exercise',
                      ),
                      const SizedBox(height: 16),
                      _editorCard(
                        tag: '茶饮',
                        title: '养生茶饮：材料与冲泡方法',
                        desc: '常见茶饮的材料、用量和冲泡时间，一看就能照着做。',
                        image: 'assets/images/wellness/seasonal_tea.jpg',
                        route: '/wellness-category/tea',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      )),
    );
  }

  Future<void> _loadDailyAdvice() async {
    try {
      String solarTerm = '';
      String timeOfDay = '';

      // Fetch solar term
      final solarRes = await _api.get('/api/v1/solar-terms/today');
      if (solarRes.data is Map) {
        final d = solarRes.data as Map<String, dynamic>;
        solarTerm = d['name'] as String? ?? '';
      }

      // Compute current 时辰
      final hour = DateTime.now().hour;
      const shiChen = [
        '子时', '丑时', '丑时', '寅时', '寅时', '卯时',
        '卯时', '辰时', '辰时', '巳时', '巳时', '午时',
        '午时', '未时', '未时', '申时', '申时', '酉时',
        '酉时', '戌时', '戌时', '亥时', '亥时', '子时',
      ];
      timeOfDay = shiChen[hour];

      // Fetch daily advice
      final res = await _api.get('/api/v1/solar-wellness/daily-advice');
      if (res.data is Map) {
        final d = res.data as Map<String, dynamic>;
        if (mounted) {
          setState(() {
            final t = d['title'];
            _bannerReady = t is String && t.trim().isNotEmpty;
            _bannerTitle = d['title'] as String? ?? _bannerTitle;
            _bannerDesc = d['description'] as String? ?? d['content'] as String? ?? _bannerDesc;
            _bannerIcon = t1IconForLabel('${d['title'] ?? ''} ${d['emoji'] ?? ''}');
            if (solarTerm.isNotEmpty) {
              _bannerTag = '$solarTerm · $timeOfDay';
            }
          });
        }
        return;
      }

      // Fallback: update time-based tag even if advice API fails
      if (mounted && solarTerm.isNotEmpty) {
        setState(() => _bannerTag = '$solarTerm · $timeOfDay');
      }
    } catch (_) {
      // Keep fallback static content
    }
  }

  // ── 今日养生建议横幅 ──
  Widget _buildDailyTipBanner(bool isDark) {
    final bannerGradient = isDark
        ? [const Color(0xFF1A3D2A), const Color(0xFF2D5A3D)]
        : [const Color(0xFF2D5A3D), const Color(0xFF3E7A55)];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(ShunShiSpacing.cardPadding),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: bannerGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(ShunShiRadius.xl),
        boxShadow: ShunShiShadows.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 节气 + 时辰 标签
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        _bannerTag,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          letterSpacing: 0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      '今日建议',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white70,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  _bannerTitle,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    fontFamily: ShunShiTypography.serifFamily,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _bannerDesc,
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.white.withValues(alpha: 0.8),
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Icon(_bannerIcon, size: 26, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  // ── 渐变卡片（带动画） ──
  Widget _buildAnimatedCard({
    required int index,
    required _WellnessCategory category,
    required bool isDark,
  }) {
    final gradient = isDark ? category.darkGradient : category.lightGradient;

    return AnimatedBuilder(
      animation: _staggerController,
      builder: (context, child) {
        final scale = _scaleAnimations[index].value;
        final opacity = _fadeAnimations[index].value;

        return Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: scale,
            child: child,
          ),
        );
      },
      child: _WellnessCard(
        category: category,
        gradient: gradient,
        onTap: () => context.push(category.route),
      ),
    );
  }

  // ── 精选编辑卡片（保持原有逻辑） ──
  Widget _editorCard({
    required String tag,
    required String title,
    required String desc,
    required String image,
    required String route,
  }) {
    return GestureDetector(
      onTap: () => context.push(route),
      child: Container(
        decoration: BoxDecoration(
          color: ShunShiColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          boxShadow: ShunShiShadows.sm,
          border: Border.all(
            color: ShunShiColors.textTertiary.withValues(alpha: 0.05),
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
              child: Image.asset(
                image,
                width: 110,
                height: 140,
                fit: BoxFit.cover,
              ),
            ),
            // Right content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: ShunShiColors.apricotLight,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                tag,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: ShunShiColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w500,
                            fontFamily: ShunShiTypography.serifFamily,
                            color: ShunShiColors.textPrimary,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          desc,
                          style: const TextStyle(
                            fontSize: 12,
                            color: ShunShiColors.textSecondary,
                            height: 1.5,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                    const Row(
                      children: [
                        Text(
                          '去看看',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: ShunShiColors.secondary,
                          ),
                        ),
                        Icon(Icons.chevron_right, size: 16, color: ShunShiColors.secondary),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 可交互的渐变养生卡片 ──
class _WellnessCard extends StatefulWidget {
  final _WellnessCategory category;
  final List<Color> gradient;
  final VoidCallback onTap;

  const _WellnessCard({
    required this.category,
    required this.gradient,
    required this.onTap,
  });

  @override
  State<_WellnessCard> createState() => _WellnessCardState();
}

class _WellnessCardState extends State<_WellnessCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final hasImage = widget.category.backgroundImage != null;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeInOut,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(ShunShiRadius.xl),
          child: Stack(
            children: [
              // ── Background: image or gradient ──
              if (hasImage)
                Positioned.fill(
                  child: Image.asset(
                    widget.category.backgroundImage!,
                    fit: BoxFit.cover,
                  ),
                ),
              // ── Gradient overlay (semi-transparent to preserve image) ──
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: hasImage
                          ? [
                              Colors.black.withValues(alpha: 0.35),
                              Colors.black.withValues(alpha: 0.55),
                            ]
                          : widget.gradient,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                ),
              ),
              // ── Card content ──
              Padding(
                // 4×2 紧凑卡片：缩小内边距与图标，保证四列下标题完整显示
              padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Emoji icon
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Center(
                        child: Icon(
                          widget.category.icon,
                          size: 17,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const Spacer(),
                    // Title + Subtitle
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.category.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            fontFamily: ShunShiTypography.serifFamily,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.category.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.white.withValues(alpha: 0.75),
                            fontWeight: FontWeight.w400,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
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

/// 养生馆直达入口：助眠空间、养生日记。
class _WellnessShortcutRow extends StatelessWidget {
  const _WellnessShortcutRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: const [
        Expanded(
          child: _WellnessShortcutCard(
            key: Key('wellness-entry-sleep-sanctuary'),
            icon: Icons.nightlight_round,
            title: '助眠空间',
            subtitle: '睡前放松与陪伴',
            route: '/sleep-sanctuary',
            tint: Color(0xFF5C6BC0),
          ),
        ),
        SizedBox(width: 12),
        Expanded(
          child: _WellnessShortcutCard(
            key: Key('wellness-entry-diary'),
            icon: Icons.menu_book_outlined,
            title: '养生日记',
            subtitle: '记下今天的身心',
            route: '/diary',
            tint: Color(0xFF8A6A3B),
          ),
        ),
      ],
    );
  }
}

class _WellnessShortcutCard extends StatelessWidget {
  const _WellnessShortcutCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.route,
    required this.tint,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String route;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? ShunShiColors.darkSurfaceContainerLowest : ShunShiColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push(route),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ShunShiColors.textTertiary.withValues(alpha: 0.10)),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: tint.withValues(alpha: 0.14), shape: BoxShape.circle),
                child: Icon(icon, size: 19, color: tint),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: isDark ? ShunShiColors.darkTextPrimary : ShunShiColors.textPrimary)),
                    const SizedBox(height: 2),
                    Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: isDark ? ShunShiColors.darkTextSecondary : ShunShiColors.textSecondary)),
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

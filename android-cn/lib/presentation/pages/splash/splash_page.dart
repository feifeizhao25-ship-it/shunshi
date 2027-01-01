import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/router/widget_deep_link.dart';
import '../../../core/theme/theme.dart';
import '../../../data/storage/storage_manager.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with TickerProviderStateMixin {
  late AnimationController _mainController;
  late AnimationController _progressController;

  // Logo animations
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<double> _breathAnimation;

  // Progress bar
  late Animation<double> _progressAnimation;

  static const _sloganChars = ['顺', '时', '而', '养', ' ', '·', ' ', '自', '然', '而', '安'];

  @override
  void initState() {
    super.initState();

    // Main animation: 2s total
    _mainController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    // Progress bar controller
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    // Fade in
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.0, 0.4, curve: Curves.easeOut),
      ),
    );

    // Scale bounce: 0.6 → 1.05 → 1.0
    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.6, end: 1.08)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 60,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.08, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 40,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.0, 0.5),
      ),
    );

    // Breathing: subtle pulse after landing
    _breathAnimation = Tween<double>(begin: 1.0, end: 1.03).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.5, 1.0, curve: Curves.easeInOutSine),
      ),
    );

    // Progress bar
    _progressAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _progressController,
        curve: Curves.easeInOut,
      ),
    );

    _mainController.forward();
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) _progressController.forward();
    });

    // Navigate after animation
    Future.delayed(const Duration(milliseconds: 2200), () async {
      if (!mounted) return;
      final prefs = await SharedPreferences.getInstance();
      final onboardingCompleted = prefs.getBool('onboarding_completed') ?? false;
      final token = StorageManager.user.getToken();
      final profileCompleted = prefs.getBool('profile_completed') ?? false;

      if (!onboardingCompleted) {
        context.go('/onboarding-wellness');
      } else if (token == null) {
        context.go('/login');
      } else if (!profileCompleted) {
        context.go('/profile-setup');
      } else {
        final pending = await WidgetDeepLink.takePendingRoute();
        if (!mounted) return;
        context.go(pending ?? '/today');
      }
    });
  }

  @override
  void dispose() {
    _mainController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? ShunshiDarkColors.background : ShunshiColors.background;
    final primary = ShunshiColors.primary;
    final primaryLight = ShunshiColors.primaryLight;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {},
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                bg,
                primaryLight.withValues(alpha: 0.08),
              ],
            ),
          ),
          child: AnimatedBuilder(
            animation: Listenable.merge([_mainController, _progressController]),
            builder: (context, child) {
              return Stack(
                children: [
                  // Center content
                  Center(
                    child: FadeTransition(
                      opacity: _fadeAnimation,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Logo with growth + breath animation
                          Transform.scale(
                            scale: _breathAnimation.value * _scaleAnimation.value,
                            child: SizedBox(
                              width: 96,
                              height: 96,
                              child: Image.asset(
                                'assets/images/brand_mark.png',
                                width: 96,
                                height: 96,
                                filterQuality: FilterQuality.high,
                              ),
                            ),
                          ),
                          const SizedBox(height: ShunshiSpacing.lg),

                          // Brand name with serif gradient
                          ShaderMask(
                            shaderCallback: (bounds) => LinearGradient(
                              colors: [primary, primaryLight],
                            ).createShader(bounds),
                            child: Text(
                              '暖时禾',
                              style: TextStyle(
                                fontFamily: 'NotoSerifSC',
                                fontSize: 34,
                                fontWeight: FontWeight.w400,
                                color: Colors.white,
                                letterSpacing: 4,
                              ),
                            ),
                          ),
                          const SizedBox(height: ShunshiSpacing.sm + 4),

                          // Slogan: character-by-character fade-in
                          _buildSlogan(isDark),
                        ],
                      ),
                    ),
                  ),

                  // Bottom progress bar
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: SizedBox(
                      height: 3,
                      child: LinearProgressIndicator(
                        value: _progressAnimation.value,
                        backgroundColor: Colors.transparent,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          primary.withValues(alpha: 0.6),
                        ),
                        borderRadius: BorderRadius.circular(1.5),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Build slogan with per-character staggered fade
  Widget _buildSlogan(bool isDark) {
    final textSecondary =
        isDark ? ShunshiDarkColors.textSecondary : ShunshiColors.textSecondary;

    // Each char fades in sequentially
    final charDelay = 0.08; // 8% per char
    final startAt = 0.35; // start at 35% of main animation

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(_sloganChars.length, (i) {
        final charStart = startAt + (i * charDelay);
        final charEnd = (charStart + 0.15).clamp(0.0, 1.0);
        final opacity = _mainController.value >= charEnd
            ? 1.0
            : _mainController.value > charStart
                ? ((_mainController.value - charStart) / (charEnd - charStart))
                    .clamp(0.0, 1.0)
                : 0.0;

        final ch = _sloganChars[i];
        return AnimatedOpacity(
          opacity: opacity,
          duration: const Duration(milliseconds: 100),
          child: Text(
            ch,
            style: TextStyle(
              fontFamily: 'NotoSansSC',
              fontSize: 15,
              color: textSecondary,
              letterSpacing: ch == '·' ? 2 : 1,
            ),
          ),
        );
      }),
    );
  }
}

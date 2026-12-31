import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'desktop_shell.dart';
import '../../../design_system/theme.dart';
import '../../pages/home/elder_home_text.dart';
import '../status_bar_area.dart';

/// 底部 Tab 是否对应当前路由。`/home` 视为今日；子路由保持父 Tab 高亮。
bool shellTabIsActive(String currentPath, String tabPath) {
  var path = currentPath;
  if (path.length > 1 && path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  if (path == '/home' || path.startsWith('/home/')) {
    path = '/today${path.substring('/home'.length)}';
  }
  if (path == tabPath) return true;
  return path.startsWith('$tabPath/');
}

String shellCurrentPath(BuildContext context, {String? overridePath}) {
  if (overridePath != null && overridePath.isNotEmpty) return overridePath;
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    return router.routerDelegate.currentConfiguration.uri.path;
  }
  return GoRouterState.of(context).uri.path;
}

/// MainShell — 5 Tab 底部导航
///
/// 聊天 / 今日 / 节气 / 养生 / 我的
/// V2: theme-aware nav bar, selected pill bg, raised center tab, animated switch
class MainShell extends StatefulWidget {
  final Widget child;
  final String? currentPath;

  const MainShell({super.key, required this.child, this.currentPath});

  static const _tabs = [
    _TabDef(path: '/chat', icon: Icons.chat_bubble_outline, activeIcon: Icons.chat_bubble, label: '聊天'),
    _TabDef(path: '/today', icon: Icons.wb_sunny_outlined, activeIcon: Icons.wb_sunny, label: '今日'),
    _TabDef(path: '/solar', icon: Icons.eco_outlined, activeIcon: Icons.eco, label: '节气'),
    _TabDef(path: '/wellness', icon: Icons.spa_outlined, activeIcon: Icons.spa, label: '养生'),
    _TabDef(path: '/profile', icon: Icons.person_outline, activeIcon: Icons.person, label: '我的'),
  ];

  /// The center "today" tab index
  static const int _centerIndex = 1;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  GoRouter? _router;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.maybeOf(context);
    if (!identical(router, _router)) {
      _router?.routerDelegate.removeListener(_onRoute);
      _router = router;
      _router?.routerDelegate.addListener(_onRoute);
    }
  }

  void _onRoute() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _router?.routerDelegate.removeListener(_onRoute);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentPath = shellCurrentPath(context, overridePath: widget.currentPath);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Theme-aware colors
    final navBg = isDark
        ? ShunShiColors.darkBackground.withValues(alpha: 0.9)
        : ShunShiColors.background.withValues(alpha: 0.85);
    final borderLine = isDark
        ? ShunShiColors.darkBorderGhost
        : ShunShiColors.borderGhost;

    // Desktop / wide web: left sidebar + a centred column of at most 960px (was: the phone layout stretched to 1440px).
    if (DesktopShell.isWide(context)) {
      return PopScope(
        canPop: false,
        child: DesktopShell(
          title: '暖时禾',
          items: [for (final t in MainShell._tabs) DesktopNavItem(path: t.path, icon: t.icon, activeIcon: t.activeIcon, label: t.label)],
          currentPath: currentPath,
          onSelect: (path) => context.go(path),
          background: isDark ? ShunShiColors.darkBackground : ShunShiColors.background,
          line: borderLine,
          active: ShunShiColors.primary,
          inactive: ShunShiColors.textTertiary,
          child: widget.child,
        ),
      );
    }

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: isDark ? ShunShiColors.darkBackground : ShunShiColors.background,
        body: StatusBarArea(child: widget.child),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: navBg,
            border: Border(
              top: BorderSide(color: borderLine, width: 0.5),
            ),
          ),
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 4),
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3)),
                    child: ValueListenableBuilder<bool>(
                    valueListenable: ElderModeState.enabled,
                    builder: (context, elder, _) => Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: MainShell._tabs.asMap().entries.map((entry) {
                      final index = entry.key;
                      final tab = entry.value;
                      final isActive = shellTabIsActive(currentPath, tab.path);
                      final isCenter = index == MainShell._centerIndex;

                      if (isCenter) {
                        return _CenterNavTab(
                          icon: tab.icon,
                          activeIcon: tab.activeIcon,
                          label: tab.label,
                          isActive: isActive,
                        elder: elder,
                          onTap: () => context.go(tab.path),
                        );
                      }

                      return _NavTab(
                        icon: tab.icon,
                        activeIcon: tab.activeIcon,
                        label: tab.label,
                        isActive: isActive,
                        elder: elder,
                        isDark: isDark,
                        onTap: () => context.go(tab.path),
                      );
                    }).toList(),
                  ),
                  ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabDef {
  final String path;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _TabDef({
    required this.path,
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

/// Regular nav tab with pill background on selection
class _NavTab extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isActive;
  final bool elder;
  final bool isDark;
  final VoidCallback onTap;

  const _NavTab({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isActive,
    this.elder = false,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = ShunShiColors.primary;
    final inactiveColor = isDark
        ? ShunShiColors.darkTextTertiary
        : ShunShiColors.textTertiary;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 60,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Icon with optional pill background
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.symmetric(
                horizontal: isActive ? 14 : 0,
                vertical: isActive ? 4 : 4,
              ),
              decoration: BoxDecoration(
                color: isActive
                    ? activeColor.withValues(alpha: isDark ? 0.2 : 0.1)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (child, animation) {
                  return FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.8, end: 1.0).animate(animation),
                      child: child,
                    ),
                  );
                },
                child: Icon(
                  isActive ? activeIcon : icon,
                  key: ValueKey(isActive),
                  size: 22,
                  color: isActive ? activeColor : inactiveColor,
                ),
              ),
            ),
            const SizedBox(height: 2),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 250),
              style: TextStyle(
                fontFamily: ShunShiTypography.sansFamily,
                fontSize: elder ? ElderModeState.navLabelSize : 10,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                color: isActive ? activeColor : inactiveColor,
              ),
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }
}

/// Center raised tab — large circle button with gradient
class _CenterNavTab extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isActive;
  final bool elder;
  final VoidCallback onTap;

  const _CenterNavTab({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isActive,
    this.elder = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Raised circle button
          Transform.translate(
            offset: Offset.zero,
            child: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                gradient: isActive
                    ? const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          ShunShiColors.primary,
                          ShunShiColors.primaryLight,
                        ],
                      )
                    : null,
                color: isActive ? null : ShunShiColors.surfaceContainerLow,
                shape: BoxShape.circle,
                border: isActive ? null : Border.all(color: ShunShiColors.borderGhost),
                boxShadow: isActive
                    ? [
                        BoxShadow(
                          color: ShunShiColors.primary.withValues(alpha: 0.4),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : const [],
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (child, animation) {
                  return FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.8, end: 1.0).animate(animation),
                      child: child,
                    ),
                  );
                },
                child: Icon(
                  isActive ? activeIcon : icon,
                  key: ValueKey(isActive),
                  size: 24,
                  color: isActive ? Colors.white : ShunShiColors.textTertiary,
                ),
              ),
            ),
          ),
          // Label below — 以前往上挪 6 像素，字被圆按钮压住（问题 10）；现在留 2 像素间距。
          const SizedBox(height: 2),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 250),
            style: TextStyle(
              fontFamily: ShunShiTypography.sansFamily,
              fontSize: elder ? ElderModeState.navLabelSize : 10,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
              color: isActive ? ShunShiColors.primary : ShunShiColors.textTertiary,
            ),
            child: Text(label),
          ),
        ],
      ),
    );
  }
}

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'desktop_shell.dart';
import '../../../design_system/theme.dart';
import '../../pages/home/elder_home_text.dart';
import '../status_bar_area.dart';
import '../../../design_system/app_colors.dart';

/// MainShell — 5 Tab 底部导航
///
/// 聊天 / 今日 / 节气 / 养生 / 我的
/// 参考: FINAL_UI_STRUCTURE.md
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

class MainShell extends StatelessWidget {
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

  @override
  Widget build(BuildContext context) {
    final currentPath = shellCurrentPath(context, overridePath: this.currentPath);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background = isDark ? ShunShiColors.darkBackground : AppColors.background(context);
    final line = isDark ? ShunShiColors.darkBorderGhost : AppColors.borderGhost(context);

    // Desktop / wide web: left sidebar + a centred column of at most 960px (was: the phone layout stretched to 1440px).
    if (DesktopShell.isWide(context)) {
      return PopScope(
        canPop: false,
        child: DesktopShell(
          title: '暖时禾',
          items: [for (final t in _tabs) DesktopNavItem(path: t.path, icon: t.icon, activeIcon: t.activeIcon, label: t.label)],
          currentPath: currentPath,
          onSelect: (path) => context.go(path),
          background: background,
          line: line,
          active: isDark ? ShunShiColors.darkPrimary : AppColors.primary(context),
          inactive: isDark ? ShunShiColors.darkTextSecondary : AppColors.textTertiary(context),
          child: child,
        ),
      );
    }

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: background,
        body: StatusBarArea(child: child),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: background.withValues(alpha: 0.92),
            border: Border(
              top: BorderSide(color: line, width: 0.5),
            ),
          ),
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  // tab labels keep a 1.3 text-scale cap: five tabs cannot hold 200% type ('Wellness' broke mid-word)
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3)),
                    child: ValueListenableBuilder<bool>(
                    valueListenable: ElderModeState.enabled,
                    builder: (context, elder, _) => Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: _tabs.map((tab) {
                      final isActive = shellTabIsActive(currentPath, tab.path);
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
    final active = isDark ? ShunShiColors.darkPrimary : AppColors.primary(context);
    final inactive = isDark ? ShunShiColors.darkTextSecondary : AppColors.textTertiary(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 64,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Icon(
                isActive ? activeIcon : icon,
                key: ValueKey(isActive),
                size: 22,
                color: isActive ? active : inactive,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontFamily: ShunShiTypography.sansFamily,
                fontSize: elder ? ElderModeState.navLabelSize : 10,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                color: isActive ? active : inactive,
              ),
            ),
            if (isActive) ...[
              const SizedBox(height: 2),
              Container(
                width: 16,
                height: 2,
                decoration: BoxDecoration(
                  color: active,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

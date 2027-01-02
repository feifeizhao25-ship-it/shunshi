import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../design_system/theme.dart';
import '../../design_system/app_colors.dart';
import 'shell/desktop_shell.dart';

/// 平板和大屏不再收成 480 宽的手机条。
/// 内容加宽、字号放大，两侧用页面同色，避免米色空带。
class ResponsiveFrame extends StatefulWidget {
  const ResponsiveFrame({super.key, required this.child, this.routeListenable, this.currentPath});

  final Widget child;

  /// Rebuilds the frame when the route changes, and [currentPath] tells which route is showing. On a desktop-wide
  /// window the main shell (sidebar + content column) needs the real window width, so the narrow frame below must
  /// not clamp it (live check 2026-11-04: it clamped to 720/880dp, so the 900dp desktop breakpoint was never reached).
  final Listenable? routeListenable;
  final String Function()? currentPath;

  @override
  State<ResponsiveFrame> createState() => _ResponsiveFrameState();
}

class _ResponsiveFrameState extends State<ResponsiveFrame> {
  @override
  void initState() {
    super.initState();
    widget.routeListenable?.addListener(_onRoute);
  }

  @override
  void didUpdateWidget(ResponsiveFrame old) {
    super.didUpdateWidget(old);
    if (old.routeListenable != widget.routeListenable) {
      old.routeListenable?.removeListener(_onRoute);
      widget.routeListenable?.addListener(_onRoute);
    }
  }

  @override
  void dispose() {
    widget.routeListenable?.removeListener(_onRoute);
    super.dispose();
  }

  /// GoRouter notifies while it is being built, so a plain setState here raised "setState() called during build"
  /// (N-02/N-03). Rebuild after the current frame instead.
  bool _routeRebuildScheduled = false;

  /// GoRouter 会在自身构建过程中通知监听者，而首帧构建时调度阶段仍可能是 idle，
  /// 只判断 persistentCallbacks 会漏掉这种情况：此时 setState 会在构建中把本节点重新标脏，
  /// Debug 模式随即触发 '!_dirty' 断言，连带 Duplicate GlobalKey，整页落入错误卡片。
  /// 因此路由变化一律合并到当前帧结束后再重建，并主动请求一帧，保证 idle 时也能执行。
  void _onRoute() {
    if (!mounted || _routeRebuildScheduled) return;
    _routeRebuildScheduled = true;
    final binding = SchedulerBinding.instance;
    binding.addPostFrameCallback((_) {
      _routeRebuildScheduled = false;
      if (mounted) setState(() {});
    });
    binding.scheduleFrame();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    final media = MediaQuery.of(context);
    if (media.size.shortestSide < 600) return child;
    // The widget tree keeps one shape on every route, so the router's navigator (global keys) is never re-parented
    // when the route changes; only the numbers change. Main-tab routes on a desktop-wide window use the full width.
    final full = media.size.width >= DesktopShell.breakpoint && widget.currentPath != null && DesktopShell.isShellPath(widget.currentPath!());

    final width = media.size.width;
    final frameWidth = width >= 1100 ? 880.0 : 760.0;
    final used = full || width < frameWidth ? width : frameWidth;
    final typeScale = full ? 1.0 : (width >= 1100 ? 1.28 : 1.16);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background = isDark ? ShunShiColors.darkBackground : AppColors.background(context);

    return ColoredBox(
      color: background,
      child: Center(
        child: MediaQuery(
          data: media.copyWith(
            size: Size(used, media.size.height),
            textScaler: TextScaler.linear(media.textScaler.scale(1) * typeScale),
          ),
          child: SizedBox(
            width: used,
            height: media.size.height,
            child: child,
          ),
        ),
      ),
    );
  }
}

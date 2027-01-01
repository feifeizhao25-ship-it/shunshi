import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../design_system/theme.dart';
import 'shell/desktop_shell.dart';

/// 平板和大屏不再收成手机条。电脑端主栏走侧栏全宽，正文行宽由页面自己限制。
class ResponsiveFrame extends StatefulWidget {
  const ResponsiveFrame({super.key, required this.child, this.routeListenable, this.currentPath});

  final Widget child;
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

  void _onRoute() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    final media = MediaQuery.of(context);
    if (media.size.shortestSide < 600) return child;
    final full = media.size.width >= DesktopShell.breakpoint &&
        widget.currentPath != null &&
        DesktopShell.isShellPath(widget.currentPath!());

    final width = media.size.width;
    final frameWidth = width >= 1100 ? 880.0 : 760.0;
    final used = full || width < frameWidth ? width : frameWidth;
    final typeScale = full ? 1.0 : (width >= 1100 ? 1.28 : 1.16);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background = isDark ? ShunShiColors.darkBackground : ShunShiColors.background;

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

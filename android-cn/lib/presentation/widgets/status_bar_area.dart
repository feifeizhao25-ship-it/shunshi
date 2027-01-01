import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 顶部状态栏：浅色主题用深色图标、深色主题用浅色图标，并把内容挡在状态栏下面。
/// 「我的」「养生」页以前没设，白色图标压在浅底上看不见，往下滑内容还会顶进状态栏（问题 44）。
/// 华为等机型偶发 `padding.top == 0` 但 `viewPadding.top > 0`，这里取两者较大值，
/// 并加一层固定遮罩，避免滚动内容钻进状态栏。
class StatusBarArea extends StatelessWidget {
  const StatusBarArea({super.key, required this.child});

  final Widget child;

  static SystemUiOverlayStyle styleFor(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      // Android 看 statusBarIconBrightness，iOS 看 statusBarBrightness，两者含义相反。
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    );
  }

  /// 状态栏实际占位。padding 被祖先吃掉时退回 viewPadding。
  static double topInsetOf(BuildContext context) {
    final media = MediaQuery.of(context);
    return media.padding.top > 0 ? media.padding.top : media.viewPadding.top;
  }

  @override
  Widget build(BuildContext context) {
    final overlay = styleFor(Theme.of(context).brightness);
    if (context.dependOnInheritedWidgetOfExactType<_StatusBarScope>() != null) {
      return AnnotatedRegion<SystemUiOverlayStyle>(value: overlay, child: child);
    }

    final top = topInsetOf(context);
    final bg = Theme.of(context).scaffoldBackgroundColor;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: _StatusBarScope(
        child: Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(
              bottom: false,
              minimum: EdgeInsets.only(top: top),
              child: child,
            ),
            if (top > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: top,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          bg,
                          bg.withValues(alpha: 0.94),
                          bg.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusBarScope extends InheritedWidget {
  const _StatusBarScope({required super.child});

  @override
  bool updateShouldNotify(covariant InheritedWidget oldWidget) => false;
}

/// 系统手势条高度。Scaffold 吃掉 padding.bottom 时退回 viewPadding。
double systemBottomInset(BuildContext context) {
  final media = MediaQuery.of(context);
  return media.padding.bottom > 0 ? media.padding.bottom : media.viewPadding.bottom;
}

/// 首页滚动到底时，给底部导航和手势条留出完整露出空间。
double homeScrollBottomClearance(BuildContext context) {
  return 72 + systemBottomInset(context) + 16;
}

/// 日记等全屏页底部留白，保证保存按钮完整可见、方便点击。
double pageScrollBottomClearance(BuildContext context) {
  return 32 + systemBottomInset(context) + 24;
}

/// 全局错误处理 — 捕获 Flutter 框架与平台未处理异常，零红屏优雅降级（对齐 Figma 极简暖白规范）
library;

import 'dart:ui';

import 'package:flutter/material.dart';

class AppErrorHandler {
  static VoidCallback? onReload;
  static VoidCallback? onBack;

  static void init({VoidCallback? onReloadCallback, VoidCallback? onBackCallback}) {
    if (onReloadCallback != null) onReload = onReloadCallback;
    if (onBackCallback != null) onBack = onBackCallback;
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      debugPrint('FlutterError: ${details.exceptionAsString()}');
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      debugPrint('Unhandled: $error');
      return true;
    };
    ErrorWidget.builder = (details) => CalmErrorCard(
          onReload: onReload,
          onBack: onBack,
        );
  }
}

/// 构建失败时的平静降级卡片，代替默认红色错误屏。不依赖 Theme，避免卡片自身再抛错。
class CalmErrorCard extends StatelessWidget {
  const CalmErrorCard({super.key, this.onReload, this.onBack});

  final VoidCallback? onReload;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Material(
        key: const Key('calm-error-card'),
        color: const Color(0xFFFBF9F5),
        child: Center(
          child: Container(
            margin: const EdgeInsets.all(24),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFECE7DD)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.spa_outlined,
                  size: 36,
                  color: Color(0xFF8C7A65),
                ),
                const SizedBox(height: 14),
                const Text(
                  '页面加载遇到小状况',
                  style: TextStyle(
                    color: Color(0xFF2F2821),
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  '这一块暂时显示不出来，请返回后再试，或点「重新加载」。',
                  key: Key('calm-error-message'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF6B5E50), fontSize: 14, height: 1.5),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      key: const Key('calm-error-back'),
                      onPressed: onBack ?? () {},
                      child: const Text('返回', style: TextStyle(color: Color(0xFF6B5E50))),
                    ),
                    const SizedBox(width: 12),
                    TextButton(
                      key: const Key('calm-error-reload'),
                      onPressed: onReload ?? () {},
                      style: TextButton.styleFrom(
                        backgroundColor: const Color(0xFF3E3428),
                        foregroundColor: const Color(0xFFFFFFFF),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child: const Text('重新加载'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 错误边界 Widget — 包裹子组件，提供温和重试
class ErrorBoundary extends StatefulWidget {
  final Widget child;
  const ErrorBoundary({super.key, required this.child});

  @override
  State<ErrorBoundary> createState() => _ErrorBoundaryState();
}

class _ErrorBoundaryState extends State<ErrorBoundary> {
  bool _hasError = false;

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return CalmErrorCard(onReload: () => setState(() => _hasError = false));
    }
    return widget.child;
  }
}

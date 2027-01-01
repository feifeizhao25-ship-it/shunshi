import 'package:flutter/material.dart';

import '../../design_system/t1_widgets.dart';

/// 空状态组件
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? description;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return T1EmptyState(
      icon: icon,
      title: title,
      subtitle: description ?? '稍后再来看看。',
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }
}

/// 网络错误状态
class NetworkErrorState extends StatelessWidget {
  final VoidCallback? onRetry;

  const NetworkErrorState({super.key, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.wifi_off_rounded,
      title: '网络连接失败',
      description: '连上网络后再试一次。',
      actionLabel: '重试',
      onAction: onRetry,
    );
  }
}

/// 通用错误状态
class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const ErrorState({
    super.key,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.error_outline_rounded,
      title: '出错了',
      description: message,
      actionLabel: onRetry != null ? '重试' : null,
      onAction: onRetry,
    );
  }
}

/// 加载态说明原因和下一步，而不是只有转圈。
class LoadingExplain extends StatelessWidget {
  const LoadingExplain({super.key, this.message = '正在加载。如果一直停在这里，返回后再打开一次。'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(message, key: const Key('loading-explain'), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

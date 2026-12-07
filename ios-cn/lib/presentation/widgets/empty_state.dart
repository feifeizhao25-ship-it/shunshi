import 'package:flutter/material.dart';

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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 24),
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            if (description != null) ...[
              const SizedBox(height: 8),
              Text(
                description!,
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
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
      icon: Icons.wifi_off,
      title: '网络连接失败',
      description: '现在没有网络，所以内容没有加载出来。连上网络后再试一次。',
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
      icon: Icons.error_outline,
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

/// 空状态带下一步：说明原因，并能返回。
class EmptyNextStep extends StatelessWidget {
  const EmptyNextStep({super.key});

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return EmptyState(
      icon: Icons.inbox_outlined,
      title: '这里还没有内容',
      description: '可以换个条件，或者返回后再进来。',
      actionLabel: canPop ? '返回' : null,
      onAction: canPop ? () => Navigator.of(context).pop() : null,
    );
  }
}

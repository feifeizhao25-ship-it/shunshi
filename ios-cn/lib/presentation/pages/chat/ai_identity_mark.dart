import 'package:flutter/material.dart';

/// 对话页上的生成标识。没有开关可以关掉。
class AiIdentityMark extends StatelessWidget {
  const AiIdentityMark({super.key, this.style});

  static const label = 'AI 生成 · 不是真人';

  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Text(label, key: const Key('ai-identity-mark'), style: style);
  }
}

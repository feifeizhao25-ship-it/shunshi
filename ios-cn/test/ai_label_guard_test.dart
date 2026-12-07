import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/skills/skills_page.dart';

void main() {
  test('空白标识仍显示 AI 生成', () {
    expect(visibleAiLabel(null), 'AI 生成');
    expect(visibleAiLabel('   '), 'AI 生成');
    expect(visibleAiLabel('AI 生成'), 'AI 生成');
  });

  test('免责条没有关闭按钮', () {
    final banner = File('lib/presentation/widgets/disclaimer_banner.dart').readAsStringSync();
    expect(banner.contains('IconButton'), isFalse);
    expect(banner.contains('Switch'), isFalse);
    expect(banner.contains('AI生成'), isTrue);
  });
}

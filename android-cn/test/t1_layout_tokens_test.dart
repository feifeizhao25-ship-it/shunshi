import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/design_system/t1_ai_output.dart';
import 'package:shunshi/design_system/t1_tokens.dart';
import 'package:shunshi/design_system/t1_widgets.dart';

void main() {
  test('T1 五级字阶与灰阶符合规范', () {
    expect(T1Type.phone.bodySize, 15);
    expect(T1Type.phone.captionSize, 12);
    expect(T1Type.desktop.heroSize, 40);
    expect(T1Type.desktop.h1Size, 28);
    expect(T1Tokens.textPrimary, const Color(0xFF18181B));
    expect(T1Tokens.textSecondary, const Color(0xFF52525B));
    expect(T1Tokens.textWeak, const Color(0xFF6B6B76));
    expect(T1Tokens.bodyMaxWidth, 680);
  });

  test('AI 文本拆成结论、要点和标签', () {
    final parsed = parseT1AiText('先把晚饭提前一点。\n- 晚饭清淡\n- 早点休息\n#节气');
    expect(parsed.conclusion, contains('晚饭'));
    expect(parsed.points, isNotEmpty);
    expect(parsed.tags, contains('节气'));
  });

  testWidgets('页头、空态和合规条使用矢量图标', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            T1PageHeader(title: '养生馆', subtitle: '顺时而食，先看今天安排。', icon: Icons.spa_rounded),
            T1ComplianceBar(),
            T1EmptyState(icon: Icons.inbox_rounded, title: '还没有记录', subtitle: '先记下一件小事。'),
          ],
        ),
      ),
    ));
    expect(find.byIcon(Icons.spa_rounded), findsWidgets);
    expect(find.text('养生馆'), findsOneWidget);
    expect(find.text('还没有记录'), findsOneWidget);
    expect(find.byType(Icon), findsWidgets);
  });
}

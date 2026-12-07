import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/chat/ai_identity_mark.dart';

void main() {
  testWidgets('生成标识同时写出 AI 生成和不是真人，没有关闭开关', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: AiIdentityMark())));
    expect(find.byKey(const Key('ai-identity-mark')), findsOneWidget);
    expect(find.text('AI 生成 · 不是真人'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
  });
}

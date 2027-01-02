import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/core/utils/stream_throttle.dart';
import 'package:shunshi/presentation/widgets/error_boundary.dart';
import 'package:shunshi/presentation/widgets/structured_answer_card.dart';

void main() {
  testWidgets('P0 CalmErrorCard renders without Theme and fires callbacks', (tester) async {
    var reloaded = false;
    var backed = false;
    await tester.pumpWidget(
      CalmErrorCard(
        onReload: () => reloaded = true,
        onBack: () => backed = true,
      ),
    );
    expect(find.byKey(const Key('calm-error-card')), findsOneWidget);
    expect(find.text('重新加载'), findsOneWidget);
    expect(find.text('返回'), findsOneWidget);
    await tester.tap(find.byKey(const Key('calm-error-reload')));
    await tester.tap(find.byKey(const Key('calm-error-back')));
    expect(reloaded, isTrue);
    expect(backed, isTrue);
  });

  test('P2 StreamThrottle coalesces rapid token pushes within 60ms', () async {
    final emitted = <String>[];
    final throttle = StreamThrottle(
      interval: const Duration(milliseconds: 60),
      onEmit: emitted.add,
    );
    throttle.push('小寒');
    throttle.push('节气');
    throttle.push('宜温润');
    expect(emitted, isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 90));
    expect(emitted, ['小寒节气宜温润']);
    throttle.dispose();
  });

  testWidgets('P2 StructuredAnswerCard parses JSON and renders skeleton', (tester) async {
    final model = StructuredCardModel.parse(
      '{"headline":"小寒温润调养","summary_tags":["小寒","润燥"],"sections":[{"icon":"leaf","title":"行动建议","bullets":["早睡晚起"]}],"citations":["国家卫健委"]}',
    );
    expect(model.headline, '小寒温润调养');
    expect(model.citations, ['国家卫健委']);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: StructuredAnswerCard(model: model))));
    expect(find.byKey(const Key('structured-answer-card')), findsOneWidget);
    expect(find.text('小寒温润调养'), findsOneWidget);
  });
}

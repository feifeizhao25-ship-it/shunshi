import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/home/elder_home_text.dart';

void main() {
  tearDown(() => ReduceMotionState.set(false));

  testWidgets('打开减少动态后，子树不再播放动画', (tester) async {
    ReduceMotionState.set(true);
    await tester.pumpWidget(const MaterialApp(
      home: ReduceMotionScope(child: Text('静止')),
    ));
    final media = tester.widget<MediaQuery>(find.byType(MediaQuery).last);
    expect(media.data.disableAnimations, isTrue);
    expect(find.text('静止'), findsOneWidget);
  });

  testWidgets('默认不强制关掉系统动画', (tester) async {
    ReduceMotionState.set(false);
    await tester.pumpWidget(const MaterialApp(
      home: ReduceMotionScope(child: Text('可以动')),
    ));
    final media = tester.widget<MediaQuery>(find.byType(MediaQuery).last);
    expect(media.data.disableAnimations, isFalse);
  });
}

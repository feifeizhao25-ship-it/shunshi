import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/widgets/empty_state.dart';

void main() {
  testWidgets('空状态说明下一步，可以返回', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) {
        return TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const Scaffold(body: EmptyNextStep()))),
          child: const Text('打开'),
        );
      }),
    ));
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(find.text('这里还没有内容'), findsOneWidget);
    expect(find.text('可以换个条件，或者返回后再进来。'), findsOneWidget);
    await tester.tap(find.text('返回'));
    await tester.pumpAndSettle();
    expect(find.text('打开'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/subscription/checkout_gate.dart';

void main() {
  testWidgets('点收费入口只提示关闭，不进入支付', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showCheckoutClosed(context),
            child: const Text('收费入口关闭'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('收费入口关闭'));
    await tester.pump();
    expect(find.text(checkoutClosedMessage), findsOneWidget);
    expect(find.textContaining('支付'), findsNothing);
  });
}

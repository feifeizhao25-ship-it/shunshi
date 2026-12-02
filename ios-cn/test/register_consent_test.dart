import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/login/register_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('同意框默认不勾，不勾不能注册', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RegisterPage()));
    await tester.pump();

    final box = tester.widget<CheckboxListTile>(find.byKey(const Key('register-consent')));
    expect(box.value, isFalse);
    final button = tester.widget<FilledButton>(find.byKey(const Key('register-submit')));
    expect(button.onPressed, isNull);
    expect(find.byKey(const Key('filing-slot')), findsOneWidget);
    expect(find.textContaining('ICP'), findsNothing);
    expect(find.textContaining('待填写'), findsNothing);
    expect(find.textContaining('备案号'), findsNothing);
  });

  test('页脚号码默认是空的', () {
    expect(icpFilingNumber, isEmpty);
    expect(generativeAiFilingNumber, isEmpty);
  });
}

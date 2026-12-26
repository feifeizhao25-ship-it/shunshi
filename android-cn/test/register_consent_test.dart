import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/login/register_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('同意框和年龄确认默认不勾，不勾不能注册', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RegisterPage()));
    await tester.pump();

    final consent = tester.widget<CheckboxListTile>(find.byKey(const Key('register-consent')));
    final age = tester.widget<CheckboxListTile>(find.byKey(const Key('register-age')));
    expect(consent.value, isFalse);
    expect(age.value, isFalse);
    final button = tester.widget<FilledButton>(find.byKey(const Key('register-submit')));
    expect(button.onPressed, isNull);
    expect(find.byKey(const Key('filing-slot')), findsOneWidget);
    expect(find.textContaining('ICP'), findsNothing);
    expect(find.textContaining('待填写'), findsNothing);
    expect(find.textContaining('备案号'), findsNothing);
    expect(find.textContaining('16 周岁'), findsWidgets);
  });

  testWidgets('只勾协议不勾年龄时不能提交', (tester) async {
    Map<String, String>? sent;
    await tester.pumpWidget(MaterialApp(
      home: RegisterPage(submit: ({required email, required password, name}) async {
        sent = {'email': email, 'password': password, 'name': name ?? ''};
      }),
    ));
    await tester.pump();

    await tester.enterText(find.byKey(const Key('register-email')), 'li@example.com');
    await tester.enterText(find.byKey(const Key('register-password')), 'secret-pass');
    await tester.tap(find.byKey(const Key('register-consent')));
    await tester.pump();
    expect(tester.widget<FilledButton>(find.byKey(const Key('register-submit'))).onPressed, isNull);
    expect(sent, isNull);
  });

  testWidgets('勾选年龄和协议并填好邮箱密码后才会提交', (tester) async {
    Map<String, String>? sent;
    await tester.pumpWidget(MaterialApp(
      home: RegisterPage(submit: ({required email, required password, name}) async {
        sent = {'email': email, 'password': password, 'name': name ?? ''};
      }),
    ));
    await tester.pump();

    await tester.enterText(find.byKey(const Key('register-email')), 'li@example.com');
    await tester.enterText(find.byKey(const Key('register-password')), 'secret-pass');
    await tester.ensureVisible(find.byKey(const Key('register-age')));
    await tester.tap(find.byKey(const Key('register-age')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('register-consent')));
    await tester.tap(find.byKey(const Key('register-consent')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('register-submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(sent, {'email': 'li@example.com', 'password': 'secret-pass', 'name': ''});
    expect(find.text('注册成功'), findsOneWidget);
  });

  test('页脚号码默认是空的', () {
    expect(icpFilingNumber, isEmpty);
    expect(generativeAiFilingNumber, isEmpty);
  });
}

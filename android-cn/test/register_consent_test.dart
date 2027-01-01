import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/data/storage/storage_manager.dart';
import 'package:shunshi/presentation/pages/login/register_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageManager.init();
  });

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
        return null;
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
        return null;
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

  testWidgets('注册成功后保存登录态并进入资料引导', (tester) async {
    final router = GoRouter(
      initialLocation: '/register',
      routes: [
        GoRoute(path: '/register', builder: (_, __) => RegisterPage(submit: ({required email, required password, name}) async {
          return {
            'access_token': 'jwt-token',
            'data': {
              'token': 'jwt-token',
              'refresh_token': 'refresh-token',
              'user': {'id': 'user_abc123', 'email': email, 'name': name ?? '暖时禾用户'},
            },
          };
        })),
        GoRoute(path: '/profile-setup', builder: (_, __) => const Scaffold(body: Text('资料引导'))),
        GoRoute(path: '/home', builder: (_, __) => const Scaffold(body: Text('主界面'))),
        GoRoute(path: '/privacy-policy', builder: (_, __) => const SizedBox()),
        GoRoute(path: '/terms-and-conditions', builder: (_, __) => const SizedBox()),
      ],
    );
    await tester.pumpWidget(ProviderScope(child: MaterialApp.router(routerConfig: router)));
    await tester.pump();

    await tester.enterText(find.byKey(const Key('register-email')), 'li@example.com');
    await tester.enterText(find.byKey(const Key('register-password')), 'secret-pass');
    await tester.ensureVisible(find.byKey(const Key('register-age')));
    await tester.tap(find.byKey(const Key('register-age')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('register-consent')));
    await tester.tap(find.byKey(const Key('register-consent')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('register-submit')));
    await tester.tap(find.byKey(const Key('register-submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(StorageManager.user.getToken(), 'jwt-token');
    expect(find.text('资料引导'), findsOneWidget);
    expect(find.text('注册'), findsNothing);
  });

  test('页脚号码默认是空的', () {
    expect(icpFilingNumber, isEmpty);
    expect(generativeAiFilingNumber, isEmpty);
  });
}

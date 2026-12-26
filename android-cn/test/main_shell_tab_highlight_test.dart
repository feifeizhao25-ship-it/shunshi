import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/presentation/widgets/shell/main_shell.dart';

Widget _app(GoRouter router) => MaterialApp.router(routerConfig: router);

GoRouter _router() {
  return GoRouter(
    initialLocation: '/today',
    routes: [
      ShellRoute(
        builder: (context, state, child) => MainShell(currentPath: state.uri.path, child: child),
        routes: [
          for (final p in ['/chat', '/today', '/solar', '/wellness', '/profile', '/home'])
            GoRoute(path: p, builder: (_, __) => Scaffold(body: Text('page $p'))),
          GoRoute(path: '/solar/detail', builder: (_, __) => const Scaffold(body: Text('page /solar/detail'))),
        ],
      ),
    ],
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('底部 Tab 路径匹配：/home 视为今日，子路由保持父 Tab', () {
    expect(shellTabIsActive('/today', '/today'), isTrue);
    expect(shellTabIsActive('/home', '/today'), isTrue);
    expect(shellTabIsActive('/solar', '/solar'), isTrue);
    expect(shellTabIsActive('/solar/detail', '/solar'), isTrue);
    expect(shellTabIsActive('/chat', '/today'), isFalse);
    expect(shellTabIsActive('/profile', '/today'), isFalse);
    expect(shellTabIsActive('/solar', '/today'), isFalse);
  });

  testWidgets('点击节气、聊天、我的后，底部高亮与当前页一致，今日不再保持高亮', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final router = _router();
    await tester.pumpWidget(_app(router));
    await tester.pumpAndSettle();

    expect(find.text('page /today'), findsOneWidget);
    expect(find.byIcon(Icons.wb_sunny), findsOneWidget);

    await tester.tap(find.text('节气'));
    await tester.pumpAndSettle();
    expect(find.text('page /solar'), findsOneWidget);
    expect(find.byIcon(Icons.eco), findsOneWidget);
    expect(find.byIcon(Icons.wb_sunny), findsNothing);
    expect(find.byIcon(Icons.wb_sunny_outlined), findsOneWidget);

    await tester.tap(find.text('聊天'));
    await tester.pumpAndSettle();
    expect(find.text('page /chat'), findsOneWidget);
    expect(find.byIcon(Icons.chat_bubble), findsOneWidget);
    expect(find.byIcon(Icons.wb_sunny), findsNothing);

    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    expect(find.text('page /profile'), findsOneWidget);
    expect(find.byIcon(Icons.person), findsOneWidget);
    expect(find.byIcon(Icons.wb_sunny), findsNothing);

    router.go('/home');
    await tester.pumpAndSettle();
    expect(find.text('page /home'), findsOneWidget);
    expect(find.byIcon(Icons.wb_sunny), findsOneWidget);

    router.go('/solar/detail');
    await tester.pumpAndSettle();
    expect(find.text('page /solar/detail'), findsOneWidget);
    expect(find.byIcon(Icons.eco), findsOneWidget);
    expect(find.byIcon(Icons.wb_sunny), findsNothing);
  });
}

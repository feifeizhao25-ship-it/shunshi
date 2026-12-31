// 暖时禾节气页（底栏「节气」）：
// 1) 数据为空或加载失败时，要有中文空状态/错误提示和重试；
// 2) 作为底栏根页面时，左上不能有会把最后一页弹掉的返回键；
//    从别的页面进来时，返回键照常回到上一页。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shunshi/presentation/pages/solar/solar_term_page_v2.dart';

Widget _app(String initial) {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/solar', builder: (_, __) => const SolarTermPageV2()),
      GoRoute(
        path: '/from',
        builder: (context, __) => Scaffold(
          body: Center(
            child: TextButton(onPressed: () => context.push('/solar'), child: const Text('上一页')),
          ),
        ),
      ),
    ],
  );
  return MaterialApp.router(routerConfig: router);
}

Finder get _topBack => find.byIcon(Icons.arrow_back);

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('底栏根页面：左上不显示返回键，页面不会被弹掉', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('/solar'));
    await _settle(tester);
    expect(_topBack, findsNothing);
    expect(find.byType(SolarTermPageV2), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('没有节气数据：显示中文空状态和重试', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('/solar'));
    await _settle(tester);
    expect(find.text('节气内容加载失败，请检查网络后重试。'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
  });

  testWidgets('从别的页面进入：有返回键，点了回到上一页', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('/from'));
    await tester.tap(find.text('上一页'));
    await _settle(tester);
    expect(_topBack, findsOneWidget);
    await tester.tap(_topBack);
    await tester.pumpAndSettle();
    expect(find.text('上一页'), findsOneWidget);
  });
}

// 顺时节气页（底栏「节气」）：
// 1) 数据为空或加载失败时，不能只剩一个「50%」圆环，要有中文空状态/错误提示和重试；
// 2) 作为底栏根页面时，左上不能有会把最后一页弹掉的返回键（模拟器上点了整屏黑屏）；
//    从别的页面进来时，返回键照常回到上一页。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/core/cache/cache_service.dart';
import 'package:shunshi/core/solar_term/solar_term_table.dart';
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

Finder get _topBack => find.descendant(of: find.byType(AppBar), matching: find.byIcon(Icons.arrow_back_ios_new));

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

/// 让页面拿到「服务端给了空数据」的状态：缓存里是一份空的节气数据（与接口返回 {} 时页面拿到的一样）。
Future<void> _seedEmpty() async {
  await CacheService().set<Map<String, dynamic>>(
    CacheKeys.solarTerm('current||'),
    <String, dynamic>{},
    config: const CacheConfig(staleTime: Duration(minutes: 30), gcTime: Duration(hours: 24), persist: false),
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('底栏根页面：左上不显示返回键，页面不会被弹掉', (tester) async {
    _phone(tester);
    await _seedEmpty();
    await tester.pumpWidget(_app('/solar'));
    await _settle(tester);
    expect(_topBack, findsNothing);
    expect(find.byType(SolarTermPageV2), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('服务端给了空数据：显示中文空状态和重试，不再只剩「50%」', (tester) async {
    _phone(tester);
    await _seedEmpty();
    await tester.pumpWidget(_app('/solar'));
    await _settle(tester);
    expect(find.text('50%'), findsNothing);
    expect(find.text('暂时没有节气内容，请稍后再来看看。'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
  });

  testWidgets('从别的页面进入：有返回键，点了回到上一页', (tester) async {
    _phone(tester);
    await _seedEmpty();
    await tester.pumpWidget(_app('/from'));
    await _settle(tester);
    await tester.tap(find.text('上一页'));
    await _settle(tester);
    expect(_topBack, findsOneWidget);
    await tester.tap(_topBack);
    await _settle(tester);
    expect(find.text('上一页'), findsOneWidget);
    expect(find.byType(SolarTermPageV2), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('请求失败且没有缓存：显示加载失败提示和重试', (tester) async {
    _phone(tester);
    await CacheService().invalidateAll();
    await tester.pumpWidget(_app('/solar'));
    // 测试环境里的 HTTP 请求都会失败（flutter_test 不放行网络）；让真实 I/O 跑完再看界面。
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 500));
    }
    await _settle(tester);
    expect(find.text('50%'), findsNothing);
    expect(find.text('节气内容加载失败，请检查网络后重试。'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    final local = currentSolarTermName();
    expect(local, isNotNull);
    expect(find.byKey(const Key('solar-offline-term')), findsOneWidget);
    expect(find.text(local!), findsOneWidget);
    expect(find.byKey(const Key('solar-offline-cover')), findsOneWidget);
    if (local != '立春') expect(find.text('立春'), findsNothing);
  });
}

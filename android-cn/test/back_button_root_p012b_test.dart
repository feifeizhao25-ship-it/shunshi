// P0-12b：欢迎页和资料向导在栈底时，左上返回键不能把最后一页弹掉（模拟器上是整屏黑屏）。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/presentation/pages/onboarding/wellness_onboarding_page.dart';
import 'package:shunshi/presentation/pages/profile/profile_setup_page.dart';

/// 和 app_router 一样用 GoRouter，并且像登录后 context.go 那样让页面成为唯一一页。
Widget _app(String initial) {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/', builder: (_, __) => const WellnessOnboardingPage()),
      GoRoute(path: '/profile-setup', builder: (_, __) => const ProfileSetupPage()),
      GoRoute(
        path: '/from',
        builder: (context, __) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => context.push('/profile-setup'),
              child: const Text('上一页'),
            ),
          ),
        ),
      ),
    ],
  );
  return MaterialApp.router(routerConfig: router);
}

Finder get _topBack => find.descendant(of: find.byType(AppBar), matching: find.byIcon(Icons.arrow_back_ios_new));

/// 模拟器同尺寸（1080×2400，420 dpi）。
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('欢迎页第一屏在栈底：不显示返回键，页面一直可见', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('/'));
    await _settle(tester);
    expect(find.text('开始使用'), findsOneWidget);
    expect(_topBack, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('欢迎页第二屏点返回：回到第一屏，而不是弹掉最后一页', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('/'));
    await _settle(tester);
    await tester.tap(find.text('开始使用'));
    await _settle(tester);
    expect(find.text('先跳过'), findsOneWidget);
    await tester.tap(_topBack);
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(WellnessOnboardingPage), findsOneWidget);
    expect(find.text('开始使用'), findsOneWidget);
  });

  testWidgets('登录后 go 进资料向导（栈底）：第一步不显示返回键', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('/profile-setup'));
    await _settle(tester);
    expect(find.text('你好，怎么称呼你？'), findsOneWidget);
    expect(_topBack, findsNothing);
  });

  testWidgets('资料向导第二步点返回：回到第一步，页面仍在', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('/profile-setup'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField).first, '阿时');
    await tester.tap(find.text('下一步'));
    await _settle(tester);
    expect(find.text('你的性别是？'), findsOneWidget);
    await tester.tap(_topBack);
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(ProfileSetupPage), findsOneWidget);
    expect(find.text('你好，怎么称呼你？'), findsOneWidget);
  });

  testWidgets('从别的页 push 进来时，返回键照常回到上一页', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('/from'));
    await _settle(tester);
    await tester.tap(find.text('上一页'));
    await _settle(tester);
    expect(find.byType(ProfileSetupPage), findsOneWidget);
    await tester.tap(_topBack);
    await _settle(tester);
    expect(find.byType(ProfileSetupPage), findsNothing);
    expect(find.text('上一页'), findsOneWidget);
  });
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/presentation/pages/onboarding/wellness_onboarding_page.dart';

void main() {
  testWidgets('开始体验先完成访客登录，再进入今日', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final gate = Completer<String?>();
    var calls = 0;
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => WellnessOnboardingPage(ensureSession: () {
            calls += 1;
            return gate.future;
          }),
        ),
        GoRoute(path: '/today', builder: (_, __) => const Scaffold(body: Text('今日到了'))),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    await tester.tap(find.text('开始使用'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('先跳过'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始体验'));
    await tester.pump();

    expect(calls, 1);
    expect(find.text('今日到了'), findsNothing);

    gate.complete('guest-token');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('今日到了'), findsOneWidget);
  });
}

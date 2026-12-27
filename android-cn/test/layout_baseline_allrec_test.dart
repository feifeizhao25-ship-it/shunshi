import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/login/login_page.dart';

/// 诊断报告 G-G1 布局基线：最小屏（320×568）、最大字号、键盘弹出三种状态下，
/// 登录页不溢出，主按钮「登录」能滚到可见区域并可点。
void main() {
  const small = Size(320, 568);
  final states = <String, ({double scale, double keyboard})>{
    '最小屏 100%': (scale: 1.0, keyboard: 0),
    '最小屏 最大字号 200%': (scale: 2.0, keyboard: 0),
    '最小屏 键盘弹出': (scale: 1.0, keyboard: 260),
    '最小屏 最大字号 + 键盘弹出': (scale: 2.0, keyboard: 260),
  };
  states.forEach((name, s) {
    testWidgets('登录页 $name：不溢出，主按钮可见', (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = small;
      t.view.viewInsets = FakeViewPadding(bottom: s.keyboard);
      final semantics = t.ensureSemantics();
      addTearDown(t.view.reset);
      try {
        await t.pumpWidget(
          MaterialApp(
            builder: (context, c) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(s.scale)),
              child: c!,
            ),
            home: const LoginPage(),
          ),
        );
        await t.pump();
        expect(t.takeException(), isNull);
        final button = find.bySemanticsLabel('登录');
        expect(button, findsOneWidget);
        await t.ensureVisible(button);
        await t.pump();
        final rect = t.getRect(button);
        final visibleBottom = small.height - s.keyboard;
        expect(
          rect.top >= 0 && rect.bottom <= visibleBottom + 0.5,
          isTrue,
          reason: '主按钮 $rect 不在可见区 0..$visibleBottom',
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      } finally {
        debugDefaultTargetPlatformOverride = null;
        semantics.dispose();
      }
    });
  });
}

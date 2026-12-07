import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/presentation/pages/profile/portrait.dart';
import 'package:shunshi/presentation/pages/profile/portrait_page.dart';

void main() {
  test('没填就不编因为你选了', () {
    expect(becauseYouChose(const Portrait()), '');
  });

  test('关掉个性化就不写因为你选了', () {
    expect(becauseYouChose(const Portrait(city: '北京'), personalizationOpen: false), '');
  });

  test('六项里填了的才会写进那一句', () {
    final line = becauseYouChose(const Portrait(
      city: '北京',
      schedule: '早睡早起',
      concerns: ['睡眠'],
      diet: '素食',
      familyRole: '照顾长辈',
      timeSlot: '早晨',
    ));
    expect(line, '因为你选了北京、早睡早起、睡眠、素食、照顾长辈、早晨');
  });

  testWidgets('保存后再打开还能看到城市和那一句', (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: PortraitPage()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('portrait-city')), '杭州');
    await tester.tap(find.text('早睡早起'));
    await tester.pump();
    expect(find.text('因为你选了杭州、早睡早起'), findsOneWidget);
    await tester.tap(find.byKey(const Key('portrait-save')));
    await tester.pump();
    expect(find.text('画像已保存'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const MaterialApp(home: PortraitPage()));
    await tester.pumpAndSettle();
    expect(find.text('因为你选了杭州、早睡早起'), findsOneWidget);
  });
}

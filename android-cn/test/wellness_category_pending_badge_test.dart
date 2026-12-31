import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/presentation/pages/wellness/wellness_category_page.dart';
import 'package:shunshi/presentation/widgets/illustrated_widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  testWidgets('养生分类卡片展示待审核角标且不压住配图', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WellnessCategoryPage(type: 'tea')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('养生茶饮'), findsWidgets);
    expect(find.byKey(const Key('library-pending-badge')), findsWidgets);
    expect(find.text('待审核'), findsWidgets);

    final card = find.byType(IllustratedCard).first;
    final badge = tester.getRect(find.descendant(of: card, matching: find.byKey(const Key('library-pending-badge'))));
    final image = tester.getRect(find.descendant(of: card, matching: find.byType(Image)).first);
    expect(badge.left, greaterThanOrEqualTo(image.right - 1));
    expect(badge.overlaps(image), isFalse);
  });
}

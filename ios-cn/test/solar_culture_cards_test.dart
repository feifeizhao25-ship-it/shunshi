import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/solar/solar_culture_cards.dart';
import 'package:shunshi/presentation/pages/solar/solar_term_ai_detail_page.dart';

void main() {
  test('each solar term publishes four culture cards with sources', () {
    expect(solarTermOrder, hasLength(24));
    for (final term in solarTermOrder) {
      final cards = publishSolarCultureCards(solarCultureCards(term));
      expect(cards.map((card) => card.kind).toList(), ['物候', '食俗', '起居', '静心'], reason: term);
      expect(cards.first.source, '逸周书·时训解');
      for (final card in cards) {
        expect(card.reviewStatus, '待审核');
        expect(card.method, isNotEmpty);
        expect(card.version, '未记录');
        expect(card.source.contains('已核验'), isFalse);
        expect(card.source.contains('已审核'), isFalse);
      }
    }
  });

  test('a card without a source is not published', () {
    const blocked = SolarCultureCard(
      kind: '物候',
      body: '东风解冻',
      source: '',
      method: '文献著录',
      version: '未记录',
      reviewStatus: '待审核',
    );
    expect(publishSolarCultureCards(const [blocked]), isEmpty);
    expect(solarCultureCards('不是节气'), isEmpty);
  });

  testWidgets('立春物候卡写出逸周书且标待审核', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SolarTermAIDetailPage(termName: '立春')));
    await tester.pump();
    expect(find.textContaining('逸周书·时训解'), findsWidgets);
    expect(find.textContaining('待审核'), findsWidgets);
    expect(find.textContaining('已核验'), findsNothing);
    expect(find.textContaining('已审核'), findsNothing);
  });
}

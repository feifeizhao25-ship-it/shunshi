// 诊断报告 P1-03 / P1-09：没有具名审核记录（reviewer_named=false）的来源卡不能显示成「已核验」。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seasons/presentation/widgets/chat_sources.dart';

Widget host(List<ChatSource> s) =>
    MaterialApp(home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: ChatSourcesBar(sources: s))));

String allText(WidgetTester t) => t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? w.textSpan?.toPlainText() ?? '').join(' ');

void main() {
  final noReviewer = {'title': 'T1', 'last_verified_at': '2026-08-30', 'valid_until': '2027-02-28', 'freshness': 'current', 'reviewer_named': false};
  final named = {'title': 'T2', 'last_verified_at': '2026-08-30', 'valid_until': '2027-02-28', 'freshness': 'current', 'reviewer_named': true};
  final legacy = {'title': 'T3', 'last_verified_at': '2026-08-30', 'valid_until': '2027-02-28', 'freshness': 'current'};

  test('reviewer_named=false marks the source pending; round-trips through history JSON', () {
    final s = ChatSource.parseAll([noReviewer, named, legacy]);
    expect([for (final e in s) e.pendingReview], [true, false, false]);
    final back = ChatSource.parseAll(s.map((e) => e.toJson()).toList());
    expect([for (final e in back) e.reviewerNamed], [false, true, null]);
  });

  testWidgets('chip without a review record shows the compiled date and the pending note, not "verified"', (t) async {
    await t.pumpWidget(host(ChatSource.parseAll([noReviewer])));
    final text = allText(t);
    expect(text, contains('Compiled 2026-08-30'));
    expect(text, isNot(contains('Last verified 2026-08-30')));
    expect(text, contains('Pending review. This cannot be the only basis for a claim.'));
  });

  testWidgets('chip with a named review record keeps the verified date line', (t) async {
    await t.pumpWidget(host(ChatSource.parseAll([named])));
    final text = allText(t);
    expect(text, contains('Last verified 2026-08-30'));
    expect(text, isNot(contains('Pending review. This cannot be the only basis for a claim.')));
  });
}

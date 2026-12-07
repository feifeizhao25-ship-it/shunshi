import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/core/content_report.dart';

void main() {
  test('报告错误 24 小时后仍是待处理', () {
    final book = <String, DateTime>{};
    final opened = DateTime.utc(2026, 12, 7, 3);
    final first = openContentReport('card-1', opened, book);
    expect(first.opened, isTrue);
    expect(first.dueAt, opened.add(const Duration(hours: 24)));
    final again = openContentReport('card-1', opened.add(const Duration(hours: 3)), book);
    expect(again.opened, isFalse);
    expect(again.dueAt, first.dueAt);
    expect(overdueContentReports(book, opened.add(const Duration(hours: 23))), isEmpty);
    expect(overdueContentReports(book, opened.add(const Duration(hours: 24))), ['card-1']);
  });
}

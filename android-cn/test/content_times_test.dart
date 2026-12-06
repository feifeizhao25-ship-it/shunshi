import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/library/content_times.dart';

void main() {
  String passthrough(String raw) => raw;

  test('复核和失效都缺时写未记录', () {
    expect(contentReviewLine('', passthrough), '未记录');
    expect(contentExpiryLine('  ', passthrough), '未记录');
  });

  test('失效日已过就标已失效', () {
    final line = contentExpiryLine(
      '2020-01-01',
      passthrough,
      now: DateTime(2026, 12, 6),
    );
    expect(line, '已失效 2020-01-01');
  });

  test('还没到失效日就原样显示', () {
    final line = contentExpiryLine(
      '2099-01-01',
      passthrough,
      now: DateTime(2026, 12, 6),
    );
    expect(line, '2099-01-01');
  });
}

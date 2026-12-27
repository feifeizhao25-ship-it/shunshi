import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/library/content_times.dart';

void main() {
  String asIs(String raw) => raw;

  test('五种时间缺了都写未记录', () {
    expect(contentStampLine('  ', asIs), '未记录');
    expect(contentExpiryLine('', asIs), '未记录');
  });

  test('有日期就原样格式化，过了失效日标已失效', () {
    expect(contentStampLine('2026-01-02', asIs), '2026-01-02');
    final past = contentExpiryLine('2020-01-01', asIs, now: DateTime(2026, 12, 7));
    expect(past, '已失效 2020-01-01');
    final future = contentExpiryLine('2099-01-01', asIs, now: DateTime(2026, 12, 7));
    expect(future, '2099-01-01');
  });
}

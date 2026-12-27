import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/chat_page.dart';

void main() {
  test('没有节气名时不另写一个节气', () {
    final opening = chatOpeningFor('');
    expect(opening.text, '节气数据暂时没取到');
    expect(opening.cardTitle, '当前节气未记录');
    expect(opening.text.contains('立夏'), isFalse);
    expect(opening.text.contains('清明'), isFalse);
    expect(chatOpeningFor('小雪').cardTitle, '当前：小雪');
  });
}

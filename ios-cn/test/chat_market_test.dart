import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/chat/chat_api.dart';

void main() {
  test('国内对话标明市场 cn', () {
    expect(chatMarket, 'cn');
  });
}

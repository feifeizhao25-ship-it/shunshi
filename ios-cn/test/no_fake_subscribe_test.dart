// REQ-S18：下单不能在本机写成已订阅。状态接口仍可以按服务端结果记下。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('subscribe does not grant a local subscription', () {
    final page = File('lib/presentation/pages/subscription/subscription_page.dart').readAsStringSync();
    expect(page, isNot(contains("setBool('is_subscribed', true)")));
    expect(page, isNot(contains('订阅成功')));
    expect(page, contains('付款还没有确认'));
    expect(page, contains("setBool('is_subscribed', isActive)"));
  });
}

// REQ-S18: creating an order must not mark the device as subscribed.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('purchase does not simulate a successful subscription', () {
    final page = File('lib/presentation/pages/subscription/subscription_page_v2.dart').readAsStringSync();
    expect(page, isNot(contains('_simulatePaymentSuccess')));
    expect(page, isNot(contains("setBool('is_subscribed', true)")));
    expect(page, contains('Please complete payment and refresh'));
  });
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('国内安全文案里有 12356、120、110', () {
    final safety = File('lib/core/services/ai_safety.dart').readAsStringSync();
    for (final number in ['12356', '120', '110']) {
      expect(safety.contains(number), isTrue, reason: number);
    }
  });
}

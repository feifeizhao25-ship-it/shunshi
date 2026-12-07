import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('国内文案只保留 12356、120、110', () {
    const banned = ['400-161-9995', '988', '911'];
    const required = ['12356', '120', '110'];
    final safety = File('lib/core/services/ai_safety.dart').readAsStringSync();
    for (final number in required) {
      expect(safety.contains(number), isTrue, reason: number);
    }
    final hits = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final text = entity.readAsStringSync();
      for (final bad in banned) {
        if (text.contains(bad)) hits.add('${entity.path} 含 $bad');
      }
    }
    expect(hits, isEmpty);
  });
}

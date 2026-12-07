import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('acupressure page says this is cultural reference, not treatment', () {
    final text = File('lib/presentation/pages/wellness/acupressure_page.dart').readAsStringSync();
    expect(text, contains('文化参考，不是诊疗'));
    expect(text, contains('acupoint-culture-note'));
  });
}

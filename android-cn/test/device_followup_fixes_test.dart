import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('diet cards show a single 查看 label', () {
    final src = File('lib/presentation/pages/diet/diet_recommend_page.dart').readAsStringSync();
    expect("Text('查看'".allMatches(src).length, 1);
  });

  test('library and diet covers keep a 4:3 frame for dedicated photos', () {
    final library = File('lib/presentation/pages/library/wellness_library_page.dart').readAsStringSync();
    final widgets = File('lib/presentation/widgets/illustrated_widgets.dart').readAsStringSync();
    expect(library.contains('maxWidth * 3 / 4'), isTrue);
    expect(widgets.contains('maxWidth * 3 / 4'), isTrue);
    expect(widgets.contains('Color(0xCC000000)'), isFalse);
  });
}

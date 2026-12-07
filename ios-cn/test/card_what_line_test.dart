import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/widgets/personal_home_section.dart';

void main() {
  test('做什么最多十五个字', () {
    expect(cardWhatLine('  出门走走  '), '出门走走');
    expect(cardWhatLine('一二三四五六七八九十十一十二十三十四十五十六'), '一二三四五六七八九十十一十二十');
  });
}

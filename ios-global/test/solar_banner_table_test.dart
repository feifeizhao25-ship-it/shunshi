import 'package:flutter_test/flutter_test.dart';
import 'package:seasons/core/solar_term/solar_term_en.dart';
import 'package:seasons/core/solar_term/solar_term_table.dart';

void main() {
  test('banner follows the table instead of a fixed summer label', () {
    final winter = DateTime(2026, 12, 6);
    final shown = termAndNorthSeasonOn(winter);
    final zh = solarTermNameOn(winter);
    expect(zh, isNotNull);
    expect(shown.$1, kSolarTermEn[zh]!.$1);
    expect(shown.$1, isNot('Start of Summer'));
    expect(termAndNorthSeasonOn(DateTime(2036, 6, 1)).$1, 'Season data is not available yet');
  });
}

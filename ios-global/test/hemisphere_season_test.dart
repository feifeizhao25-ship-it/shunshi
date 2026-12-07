import 'package:flutter_test/flutter_test.dart';
import 'package:seasons/core/utils/hemisphere_service.dart';

void main() {
  test('southern December is summer and June is winter', () {
    expect(
      HemisphereService.getCurrentSeason(hemisphere: Hemisphere.south, date: DateTime(2026, 12, 15)),
      SeasonType.summer,
    );
    expect(
      HemisphereService.getCurrentSeason(hemisphere: Hemisphere.south, date: DateTime(2026, 6, 15)),
      SeasonType.winter,
    );
    expect(
      HemisphereService.getCurrentSeason(hemisphere: Hemisphere.north, date: DateTime(2026, 12, 15)),
      SeasonType.winter,
    );
  });
}

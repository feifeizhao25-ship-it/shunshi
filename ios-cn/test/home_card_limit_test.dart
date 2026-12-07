import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/widgets/personal_home_section.dart';

void main() {
  test('首页一主三辅，最多四张', () {
    expect(homeCardsWithinLimit([1, 2, 3]), [1, 2, 3]);
    expect(homeCardsWithinLimit([1, 2, 3, 4, 5, 6]), [1, 2, 3, 4]);
  });
}

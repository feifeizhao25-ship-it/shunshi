import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/end_companion.dart';

void main() {
  test('结束陪伴说明这是人工智能，并可以再开始', () {
    expect(endCompanionText, contains('人工智能'));
    expect(endCompanionText, contains('不是真人'));
    expect(endCompanionText, contains('再开始'));
  });
}

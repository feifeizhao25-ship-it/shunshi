import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/family/family_care_copy.dart';

void main() {
  test('家人节气关怀展示去掉重复前缀', () {
    expect(cleanFamilyCareLine('饮食：饮食：可以准备家常应季饭菜。'), '可以准备家常应季饭菜。');
    expect(cleanFamilyCareLine('作息：第1天作息：晚上按时休息。'), '晚上按时休息。');
    expect(displayFamilyCareLine('饮食：', '饮食：饮食：清淡'), '饮食：清淡');
    expect(displayFamilyCareLine('作息：', '作息：第1天作息：按时休息'), '作息：按时休息');
    expect(displayFamilyCareLine('禁忌：', '不吃香菜'), '禁忌：不吃香菜');
  });
}

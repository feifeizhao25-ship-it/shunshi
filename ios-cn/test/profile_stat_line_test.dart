import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/account/account_surface.dart';

void main() {
  test('counts stay blank until loaded and membership follows the tier', () {
    expect(profileStatLine(null), '未记录');
    expect(profileStatLine(0), '0');
    expect(profileStatLine(12), '12');
    expect(membershipLabel(loggedIn: false, active: true), '未登录');
    expect(membershipLabel(loggedIn: true, active: null), '状态待查询');
    expect(membershipLabel(loggedIn: true, active: false), '免费版');
    expect(membershipLabel(loggedIn: true, active: true), '会员');
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/data/models/subscription.dart';
import 'package:shunshi/data/services/store_service.dart';

const _omit = Object();

void main() {
  test('月价为空时回退年价，不把付费档显示成免费', () {
    final plan = SubscriptionPlan.fromJson({
      'id': 'yiyang',
      'name': '颐养版',
      'price_cents': null,
      'price_yearly_cents': 68000,
      'features': <String, dynamic>{},
    });
    expect(plan.priceCents, 68000);
    expect(plan.priceDisplay, '¥680');
  });

  test('365 天商品按年展示，30 天商品按月展示', () {
    final yearly = SubscriptionPlan.fromJson({
      'product_id': 'yangxin_yearly',
      'name': '养心版·年付',
      'price_cents': 28000,
      'duration_days': 365,
      'description': '每天 100 次对话+今日计划，适合养生爱好者',
      'features': {'basic_chat': true, 'today_plan': true},
    });
    expect(yearly.periodName, '年');
    expect(yearly.period, 'year');
    expect(yearly.description, contains('100'));
    expect(yearly.familySeats, 0);

    final monthly = SubscriptionPlan.fromJson({
      'product_id': 'jiahe_monthly',
      'name': '家和版·月付',
      'tier': 'jiahe',
      'price_cents': 12800,
      'duration_days': 30,
      'family_seats': 2,
      'features': {'family': true},
    });
    expect(monthly.periodName, '月');
    expect(monthly.period, 'month');
    expect(monthly.priceDisplay, '¥128');
    expect(monthly.familySeats, 2);
  });

  test('family_seats 只接受接口里的非负整数', () {
    SubscriptionPlan parse(Object? seats) {
      final json = <String, dynamic>{
        'id': 'jiahe',
        'name': '家和版',
        'price_cents': 128000,
        'level': 3,
        'on_sale': true,
      };
      if (seats != _omit) json['family_seats'] = seats;
      return SubscriptionPlan.fromJson(json);
    }

    expect(parse(_omit).familySeats, 0);
    expect(parse(null).familySeats, 0);
    expect(parse(0).familySeats, 0);
    expect(parse(2).familySeats, 2);
    expect(parse(2.0).familySeats, 2);
    expect(parse(-1).familySeats, 0);
    expect(parse(2.9).familySeats, 0);
    expect(parse(double.nan).familySeats, 0);
    expect(parse(double.infinity).familySeats, 0);
    expect(parse('2').familySeats, 0);
    expect(parse(true).familySeats, 0);
  });

  test('商店拉取养心、颐养、家和的月付与年付商品', () {
    expect(StoreService.productIds.values.toSet(), {
      'com.shunshi.yangxin.monthly',
      'com.shunshi.yangxin.yearly',
      'com.shunshi.yiyang.monthly',
      'com.shunshi.yiyang.yearly',
      'com.shunshi.jiahe.monthly',
      'com.shunshi.jiahe.yearly',
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/data/models/subscription.dart';
import 'package:shunshi/data/services/rights_snapshot.dart';

void main() {
  const expires = 1800000000;

  test('会员状态和用量接口读出同一档位、额度和到期', () {
    final membership = {
      'success': true,
      'active': true,
      'plan': 'yiyang',
      'expires_at': expires,
      'data': {
        'plan': 'yiyang',
        'is_active': true,
        'expires_at': expires,
        'features': {'daily_chat_limit': 200, 'basic_chat': true},
      },
    };
    final usage = {
      'plan': 'yiyang',
      'active': true,
      'expires_at': expires,
      'items': [
        {'key': 'chat_messages', 'limit': 200},
      ],
    };
    final fromMembership = rightsFromBody(membership)!;
    final fromUsage = rightsFromBody(usage)!;
    expect(sameRights(fromMembership, fromUsage), isTrue);
    expect(fromMembership.dailyChatLimit, 200);
    expect(fromMembership.active, isTrue);

    final status = UserSubscriptionStatus.fromJson(Map<String, dynamic>.from(membership['data'] as Map));
    expect(status.planId, 'yiyang');
    expect(status.dailyChatLimit, 200);
    expect(status.expiresAt, fromMembership.expiresAt);
  });

  test('premium 不是免费档；查不到额度时不编数字', () {
    expect(paidTierKey('premium'), 'serenity');
    expect(paidTierKey('free'), 'free');
    expect(paidTierKey('family'), 'family');
    expect(chatLimitFrom({'features': {'basic_chat': true}}), isNull);
  });
}

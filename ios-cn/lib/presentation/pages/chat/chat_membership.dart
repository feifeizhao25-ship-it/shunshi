/// Only verified membership fields grant a paid badge. Quotas are enforced by
/// the chat API; the membership response does not contain a remaining count.
bool parseChatMembership(dynamic body) {
  if (body is! Map || body['success'] != true || body['data'] is! Map) {
    throw const FormatException('会员状态响应无效');
  }
  final data = body['data'] as Map;
  final plan = data['plan'];
  final active = data['is_active'];
  if (active is! bool ||
      !['free', 'yangxin', 'yiyang', 'jiahe'].contains(plan)) {
    throw const FormatException('会员状态不完整');
  }
  if (active != (plan != 'free')) {
    throw const FormatException('会员状态不一致');
  }
  return active;
}

const _planNames = <String, String>{
  'free': '免费版',
  'yangxin': '内容订阅',
  'yiyang': '会员',
  'jiahe': '家和版',
};

/// Settings, membership center, and chat all read the same entitlement row.
/// Free users are 「免费版」. Paid users keep the server plan name.
class MembershipDisplay {
  const MembershipDisplay({required this.active, required this.planName});

  final bool active;
  final String planName;
}

MembershipDisplay parseMembershipDisplay(dynamic body) {
  final paid = parseChatMembership(body);
  final data = (body as Map)['data'] as Map;
  if (!paid) return const MembershipDisplay(active: false, planName: '免费版');
  final rawName = data['plan_name'];
  final named = rawName is String ? rawName.trim() : '';
  final plan = data['plan']?.toString() ?? '';
  return MembershipDisplay(
    active: true,
    planName: named.isNotEmpty ? named : (_planNames[plan] ?? '会员'),
  );
}

/// `/api/v1/auth/me` already carries the same entitlement flags. Used only
/// after `/subscription/status` could not be read.
MembershipDisplay? parseAuthMeMembership(dynamic body) {
  if (body is! Map || body['success'] != true || body['data'] is! Map) {
    return null;
  }
  final data = body['data'] as Map;
  final premium = data['is_premium'];
  final plan = data['subscription_plan'] ?? data['subscription_type'];
  if (premium is! bool || plan is! String) return null;
  if (!_planNames.containsKey(plan)) return null;
  if (premium != (plan != 'free')) return null;
  return MembershipDisplay(active: premium, planName: _planNames[plan]!);
}

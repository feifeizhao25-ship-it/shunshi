/// 国内版会员展示的单一读法。
///
/// 会员状态接口和用量接口都从权益表来。档位、是否有效、到期、每日对话额度必须读同一组字段。
/// 额度缺失时返回 null，不写成一个假数字。
class RightsView {
  final String plan;
  final bool active;
  final DateTime? expiresAt;
  final int? dailyChatLimit;

  const RightsView({
    required this.plan,
    required this.active,
    this.expiresAt,
    this.dailyChatLimit,
  });
}

DateTime? parseRightsExpiry(dynamic raw) {
  if (raw is num && raw.isFinite) {
    return DateTime.fromMillisecondsSinceEpoch((raw * 1000).round(), isUtc: true);
  }
  if (raw is String && raw.trim().isNotEmpty) return DateTime.tryParse(raw);
  return null;
}

int? chatLimitFrom(Map body) {
  final features = body['features'];
  final fromFeatures = features is Map ? features['daily_chat_limit'] : null;
  if (fromFeatures is num) return fromFeatures.toInt();
  if (body['daily_chat_limit'] is num) return (body['daily_chat_limit'] as num).toInt();
  final items = body['items'];
  if (items is List) {
    for (final item in items) {
      if (item is Map && item['key'] == 'chat_messages' && item['limit'] is num) {
        return (item['limit'] as num).toInt();
      }
    }
  }
  return null;
}

RightsView? rightsFromBody(dynamic body) {
  if (body is! Map) return null;
  final data = body['data'] is Map ? Map<String, dynamic>.from(body['data'] as Map) : Map<String, dynamic>.from(body);
  final plan = (data['plan'] ?? body['plan'] ?? '').toString();
  if (plan.isEmpty) return null;
  final activeRaw = data.containsKey('is_active')
      ? data['is_active']
      : (body.containsKey('active') ? body['active'] : data['active']);
  if (activeRaw is! bool) return null;
  final top = Map<String, dynamic>.from(body);
  return RightsView(
    plan: plan,
    active: activeRaw,
    expiresAt: parseRightsExpiry(data['expires_at'] ?? body['expires_at']),
    dailyChatLimit: chatLimitFrom(data) ?? chatLimitFrom(top),
  );
}

bool sameRights(RightsView a, RightsView b) {
  return a.plan == b.plan &&
      a.active == b.active &&
      a.dailyChatLimit == b.dailyChatLimit &&
      _sameExpiry(a.expiresAt, b.expiresAt);
}

bool _sameExpiry(DateTime? a, DateTime? b) {
  if (a == null || b == null) return a == null && b == null;
  return a.toUtc().millisecondsSinceEpoch == b.toUtc().millisecondsSinceEpoch;
}

/// 国际订阅状态里的 tier。`premium` 是付费，不能落成 free。
String paidTierKey(String raw) {
  switch (raw) {
    case 'family':
    case 'jiahe':
      return 'family';
    case 'harmony':
      return 'harmony';
    case 'premium':
    case 'plus':
    case 'pro':
    case 'serenity':
    case 'yangxin':
    case 'yiyang':
      return 'serenity';
    default:
      return 'free';
  }
}

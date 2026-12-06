/// 数据模型 - 订阅
class Subscription {
  final String id;
  final String userId;
  final String planType;
  final String? paymentMethod;
  final DateTime startedAt;
  final DateTime? expiresAt;
  final bool isActive;

  Subscription({
    required this.id,
    required this.userId,
    required this.planType,
    this.paymentMethod,
    required this.startedAt,
    this.expiresAt,
    this.isActive = true,
  });

  factory Subscription.fromJson(Map<String, dynamic> json) {
    return Subscription(
      id: json['id'] ?? '',
      userId: json['user_id'] ?? '',
      planType: json['plan_type'] ?? 'free',
      paymentMethod: json['payment_method'],
      startedAt: json['started_at'] != null
          ? DateTime.parse(json['started_at'])
          : DateTime.now(),
      expiresAt: json['expires_at'] != null
          ? DateTime.parse(json['expires_at'])
          : null,
      isActive: json['is_active'] ?? true,
    );
  }
}

/// 席位只读接口的 family_seats。缺字段、负数、非数或带小数时为 0，不按 level 猜人数。
int _familySeatsFromServer(Map<String, dynamic> json) {
  final raw = json['family_seats'];
  if (raw is! num || !raw.isFinite || raw < 0) return 0;
  final seats = raw.toInt();
  if (seats.toDouble() != raw.toDouble()) return 0;
  return seats;
}

/// 订阅计划（从前端固定写入，对应后端4个层级）
class SubscriptionPlan {
  final String id;
  final String? tier;
  final String name;
  final int priceCents;
  final int? priceYearlyCents;
  final String? period;
  final String? periodName;
  final String description;
  final Map<String, bool> features;
  final bool isCurrent;
  final int familySeats;
  final bool isRecommended;

  SubscriptionPlan({
    required this.id,
    this.tier,
    required this.name,
    required this.priceCents,
    this.priceYearlyCents,
    this.period,
    this.periodName,
    required this.description,
    required this.features,
    this.isCurrent = false,
    this.familySeats = 0,
    this.isRecommended = false,
  });

  String get priceDisplay {
    if (priceCents == 0) return '免费';
    return '¥${(priceCents / 100).toStringAsFixed(priceCents % 100 == 0 ? 0 : 2)}';
  }

  String get priceYearlyDisplay {
    if (priceYearlyCents == null) return '';
    return '¥${(priceYearlyCents! / 100).toStringAsFixed(priceYearlyCents! % 100 == 0 ? 0 : 2)}';
  }

  factory SubscriptionPlan.fromJson(
    Map<String, dynamic> json, {
    bool recommended = false,
  }) {
    // Support both price (yuan) and price_cents (fen)
    int priceCents;
    if (json.containsKey('price_cents')) {
      // 0S3 付费档只卖年付：月价为空时用年价，避免把付费档显示成「免费」
      priceCents = json['price_cents'] ?? json['price_yearly_cents'] ?? 0;
    } else if (json['price'] is num) {
      priceCents = ((json['price'] as num) * 100).round();
    } else if (json['price_yearly'] is num) {
      priceCents = ((json['price_yearly'] as num) * 100).round();
    } else {
      priceCents = 0;
    }
    // Map level to description and features
    final level = json['level'] as int? ?? 0;
    final descMap = {
      0: '基础功能',
      1: '年付内容订阅',
      2: '年付会员',
    };
    final featMap = {
      0: {'basic_chat': true},
      1: {'basic_chat': true, 'unlimited_chat': false, 'today_plan': true},
      2: {
        'basic_chat': true,
        'unlimited_chat': false,
        'today_plan': true,
      },
      3: {
        'basic_chat': true,
        'unlimited_chat': false,
        'today_plan': true,
        'family': true,
      },
    };
    return SubscriptionPlan(
      id: json['id'] ?? json['product_id'] ?? 'free',
      name: json['name'] ?? '',
      tier: json['tier'],
      priceCents: priceCents,
      priceYearlyCents: json['price_yearly_cents'],
      period:
          json['period'] ??
          ((json['duration_days'] is num && (json['duration_days'] as num) >= 365)
              ? 'year'
              : (json['duration_days'] != null
                  ? 'day'
                  : 'year')),
      periodName:
          json['period_name'] ??
          ((json['duration_days'] is num && (json['duration_days'] as num) >= 365)
              ? '年'
              : (json['duration_days'] != null
                  ? '${json['duration_days']}天'
                  : '年')),
      description: json['description'] ??
          (priceCents > 0 ? '年付，次数以订单页说明为准' : (descMap[level] ?? '')),
      features: Map<String, bool>.from(
        json['features'] ?? featMap[level] ?? {},
      ),
      isCurrent: json['is_current'] ?? json['is_current_tier'] ?? false,
      familySeats: _familySeatsFromServer(json),
      isRecommended: recommended || level == 2,
    );
  }
}

/// 订单信息
class SubscriptionOrder {
  final String orderId;
  final String planId;
  final int amountCents;
  final String status;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final String? paymentUrl;
  final String? paymentScene;
  final Map<String, dynamic>? appPayParams;

  SubscriptionOrder({
    required this.orderId,
    required this.planId,
    required this.amountCents,
    required this.status,
    required this.createdAt,
    this.expiresAt,
    this.paymentUrl,
    this.paymentScene,
    this.appPayParams,
  });

  factory SubscriptionOrder.fromJson(Map<String, dynamic> json) {
    return SubscriptionOrder(
      orderId: json['order_id'] ?? json['id'] ?? '',
      planId: json['plan_id'] ?? '',
      amountCents: json['amount_cents'] ?? 0,
      status: json['status'] ?? 'pending',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
      expiresAt: json['expires_at'] != null
          ? DateTime.parse(json['expires_at'])
          : null,
      paymentUrl: json['pay_url'] ?? json['payment_url'],
      paymentScene: json['payment_scene'],
      appPayParams: json['app_pay_params'] == null
          ? null
          : Map<String, dynamic>.from(json['app_pay_params']),
    );
  }
}

/// 用户订阅状态
class UserSubscriptionStatus {
  final String planId;
  final String planName;
  final bool isActive;
  final DateTime? expiresAt;
  final int dayRemaining;
  final Map<String, bool> features;
  final String membershipState;
  final String? previousPlanName;
  final int? dailyChatLimit;

  UserSubscriptionStatus({
    required this.planId,
    required this.planName,
    required this.isActive,
    this.expiresAt,
    this.dayRemaining = 0,
    required this.features,
    this.membershipState = 'free',
    this.previousPlanName,
    this.dailyChatLimit,
  });

  bool get expired => membershipState == 'expired';

  /// 会员中心标题。过期时写明到期日，不再写成免费版。
  String get headline {
    if (!expired) return planName;
    final d = expiresAt?.toLocal();
    if (d == null) return '已过期';
    return '已过期（${d.year}年${d.month}月${d.day}日到期）';
  }

  factory UserSubscriptionStatus.fromJson(Map<String, dynamic> json) {
    final active = json['is_active'] == true;
    return UserSubscriptionStatus(
      planId: json['plan_id'] ?? json['plan'] ?? 'free',
      planName: json['plan_name'] ?? '免费版',
      isActive: active,
      expiresAt: _parseMembershipExpiry(json['expires_at']),
      dayRemaining: json['day_remaining'] ?? 0,
      membershipState: json['membership_state'] as String? ?? (active ? 'active' : 'free'),
      previousPlanName: json['previous_plan_name'] as String?,
      dailyChatLimit: json['features'] is Map && (json['features'] as Map)['daily_chat_limit'] is num
          ? ((json['features'] as Map)['daily_chat_limit'] as num).toInt()
          : null,
      // features 里混有 daily_chat_limit 等数字项，强转 bool 会抛错并让整页显示“查询失败”
      features: json['features'] is Map
          ? Map<String, bool>.fromEntries(
              (json['features'] as Map).entries
                  .where((e) => e.value is bool)
                  .map((e) => MapEntry(e.key.toString(), e.value as bool)),
            )
          : const <String, bool>{},
    );
  }
}

// The status API uses Unix seconds; older responses used ISO dates.
DateTime? _parseMembershipExpiry(dynamic value) {
  if (value is num && value.isFinite) {
    final milliseconds = value * 1000;
    if (milliseconds.abs() > 8640000000000000) return null;
    return DateTime.fromMillisecondsSinceEpoch(
      milliseconds.toInt(),
      isUtc: true,
    );
  }
  return value is String ? DateTime.tryParse(value) : null;
}

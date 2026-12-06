import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/config/app_config.dart';
import '../../../design_system/theme.dart';
import '../pages/subscription/checkout_gate.dart';
import '../../design_system/app_colors.dart';

/// 首页会员权益卡片 — 仅 free tier 展示
class MembershipCard extends StatefulWidget {
  const MembershipCard({super.key});

  @override
  State<MembershipCard> createState() => _MembershipCardState();
}

class _MembershipCardState extends State<MembershipCard> {
  bool _isSubscribed = false;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _checkSubscription();
  }

  Future<void> _checkSubscription() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() => _isSubscribed = prefs.getBool('is_subscribed') ?? false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed || _isSubscribed) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFF8E1), Color(0xFFFFECB3)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ShunShiColors.gold.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题行
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: ShunShiColors.gold.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.star_rounded, size: 22, color: ShunShiColors.gold),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  '内容订阅会员',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF5D4037),
                    fontFamily: ShunShiTypography.serifFamily,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _dismissed = true),
                child: const Icon(Icons.close, size: 18, color: Color(0xFF8D6E63)),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 权益列表
          ...[
            ('💬', '更多每日对话次数'),
            ('📅', '今日计划'),
            ('🌿', '年付：内容订阅 ¥399 / 会员 ¥888'),
          ].map((item) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Text(item.$1, style: const TextStyle(fontSize: 16)),
                const SizedBox(width: 10),
                Text(
                  item.$2,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF5D4037),
                    fontFamily: ShunShiTypography.sansFamily,
                  ),
                ),
              ],
            ),
          )),

          const SizedBox(height: 16),

          // 开通按钮
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton(
              onPressed: () {
                if (AppConfig.paidCheckoutOpen) {
                  context.push('/subscription');
                } else {
                  showCheckoutClosed(context);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: ShunShiColors.gold,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              child: const Text(
                AppConfig.paidCheckoutOpen ? '去开通' : '收费入口关闭',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  fontFamily: ShunShiTypography.sansFamily,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Token余额提示条 — 嵌入 chat_page 顶部
class TokenBalanceBar extends StatelessWidget {
  final int remaining;
  final int limit;
  final bool isVip;
  final VoidCallback? onTapUpgrade;

  const TokenBalanceBar({
    super.key,
    required this.remaining,
    required this.limit,
    required this.isVip,
    this.onTapUpgrade,
  });

  @override
  Widget build(BuildContext context) {
    if (isVip) return const SizedBox.shrink();

    final isLow = remaining < 3;
    return GestureDetector(
      onTap: isLow ? onTapUpgrade : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isLow
              ? Colors.orange.withValues(alpha: 0.1)
              : AppColors.primary(context).withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isLow
                ? Colors.orange.withValues(alpha: 0.2)
                : AppColors.primary(context).withValues(alpha: 0.1),
          ),
        ),
        child: Row(
          children: [
            Icon(
              isLow ? Icons.warning_amber_rounded : Icons.chat_bubble_outline_rounded,
              size: 16,
              color: isLow ? Colors.orange : AppColors.primary(context),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isLow
                    ? '升级会员，每天更多对话'
                    : '今日对话剩余 $remaining 次',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: isLow ? Colors.orange : AppColors.primary(context),
                  fontFamily: ShunShiTypography.sansFamily,
                ),
              ),
            ),
            if (isLow)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.orange,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  '升级',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

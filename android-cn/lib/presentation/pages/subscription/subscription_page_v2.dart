import 'package:flutter/material.dart';
import '../../widgets/illustrated_widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../design_system/theme.dart';
import '../../../design_system/app_colors.dart';
import '../../../data/datasources/subscription_service.dart';
import '../../../data/models/subscription.dart';
import '../../../data/services/wechat_pay_client.dart';

class SubscriptionPageV2 extends StatefulWidget {
  const SubscriptionPageV2({
    super.key,
    this.loadPlans,
    this.loadStatus,
    this.choosePaymentMethod,
    this.createOrder,
  });
  final Future<List<SubscriptionPlan>> Function()? loadPlans;
  final Future<UserSubscriptionStatus> Function()? loadStatus;
  final Future<String?> Function()? choosePaymentMethod;
  final Future<SubscriptionOrder?> Function(String, String)? createOrder;

  @override
  State<SubscriptionPageV2> createState() => _SubscriptionPageV2State();
}

class _SubscriptionPageV2State extends State<SubscriptionPageV2> {
  List<SubscriptionPlan> _plans = [];
  UserSubscriptionStatus? _currentStatus;
  bool _loading = true;
  String? _purchasingPlanId;
  String? _orderMessage;
  String? _loadError;
  int _loadGeneration = 0;
  bool _yearly = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final generation = ++_loadGeneration;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final results = await Future.wait([
        (widget.loadPlans ?? SubscriptionService.getPlans)(),
        (widget.loadStatus ?? SubscriptionService.getCurrentStatus)(),
      ]);
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _plans = results[0] as List<SubscriptionPlan>;
          _currentStatus = results[1] as UserSubscriptionStatus;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _loading = false;
          _currentStatus = null;
          _plans = [];
          _loadError = '会员或套餐信息暂时无法查询，请检查网络后重试';
        });
      }
    }
  }

  Future<void> _purchase(SubscriptionPlan plan) async {
    if (_purchasingPlanId != null || _loading || _loadError != null) return;
    if (plan.priceCents == 0) {
      _showToast('当前已是${plan.name}');
      return;
    }
    setState(() {
      _purchasingPlanId = plan.id;
      _orderMessage = null;
    });
    try {
      final paymentMethod =
          await (widget.choosePaymentMethod ?? _choosePaymentMethod)();
      if (paymentMethod == null || !mounted) return;
      final order = widget.createOrder != null
          ? await widget.createOrder!(plan.id, paymentMethod)
          : await SubscriptionService.createOrder(
              plan.id,
              period: _yearly ? 12 : 1,
              platform: paymentMethod,
              paymentScene: paymentMethod == 'wechat' && !kIsWeb
                  ? 'app'
                  : 'native',
            );
      if (order == null) {
        if (mounted) {
          setState(() => _purchasingPlanId = null);
          _showToast('创建订单失败，请稍后重试');
        }
        return;
      }

      // 扫码支付场景：展示支付信息
      if (mounted) {
        setState(() {
          _orderMessage =
              '订单已创建：¥${(order.amountCents / 100).toStringAsFixed(2)}\n请完成支付后刷新页面';
        });
        if (paymentMethod == 'wechat' && order.appPayParams != null) {
          final launched = await WechatPayClient.pay(order.appPayParams!);
          if (!launched) {
            _showToast('无法调起微信支付，请检查微信安装及应用签名配置');
            return;
          }
        } else if (paymentMethod == 'wechat' && order.paymentUrl != null) {
          await _showWechatQr(order.paymentUrl!);
        } else {
          final paymentUrl = order.paymentUrl;
          if (paymentUrl == null || paymentUrl.isEmpty) {
            _showToast('支付渠道未返回有效链接，请稍后重试');
            return;
          }
          final launched = await launchUrl(
            Uri.parse(paymentUrl),
            mode: LaunchMode.externalApplication,
          );
          if (!launched) {
            _showToast('无法打开支付宝，请检查是否已安装');
            return;
          }
        }
        final status = await SubscriptionService.pollOrderStatus(order.orderId);
        if (status == 'paid' && mounted) {
          await _loadData();
          if (!mounted) return;
          final active =
              _loadError == null &&
              _currentStatus?.isActive == true &&
              _currentStatus?.planId == (plan.tier ?? plan.id);
          _showToast(active ? '支付已确认，当前会员权益已生效' : '支付已确认，会员权益仍待核实，请稍后刷新');
        } else if (mounted) {
          _showToast('尚未收到支付确认，可稍后在会员中心刷新');
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _purchasingPlanId = null);
        _showToast('购买请求失败，请稍后重试');
      }
    } finally {
      if (mounted) setState(() => _purchasingPlanId = null);
    }
  }

  Future<String?> _choosePaymentMethod() {
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '选择支付方式',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(
                  Icons.chat_bubble,
                  color: Color(0xFF07C160),
                ),
                title: const Text('微信支付'),
                subtitle: Text(kIsWeb ? '生成二维码后使用微信扫码' : '安全调起微信完成支付'),
                onTap: () => Navigator.pop(context, 'wechat'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.account_balance_wallet,
                  color: Color(0xFF1677FF),
                ),
                title: const Text('支付宝'),
                subtitle: const Text('安全调起支付宝完成支付'),
                onTap: () => Navigator.pop(context, 'alipay'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showWechatQr(String codeUrl) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('微信扫码支付'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            QrImageView(data: codeUrl, size: 220, semanticsLabel: '微信支付二维码'),
            const SizedBox(height: 12),
            const Text('请使用微信扫描二维码。支付结果以服务端通知为准。'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('我已完成支付'),
          ),
        ],
      ),
    );
  }

  Future<void> _refreshMembership() async {
    await _loadData();
    if (!mounted) return;
    _showToast(_loadError != null ? '会员状态尚未确认，请稍后重试' : '已从服务端更新会员状态');
  }

  void _showToast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? ShunShiColors.darkBackground : ShunShiColors.background;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        leading: IconButton(
          tooltip: '返回',
          icon: Icon(Icons.arrow_back, color: AppColors.textPrimary(context)),
          onPressed: () => context.pop(),
        ),
        title: Text(
          '会员中心',
          style: TextStyle(
            fontFamily: ShunShiTypography.serifFamily,
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary(context), // 深色模式下跟主题走（问题 19）
          ),
        ),
        actions: [
          TextButton(
            onPressed: _loading ? null : _refreshMembership,
            child: Text(
              '刷新会员',
              style: TextStyle(
                fontSize: 13,
                color: ShunShiColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: ShunShiColors.primary),
            )
          : _loadError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off, size: 40),
                    const SizedBox(height: 16),
                    Text(_loadError!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: _loadData,
                      child: const Text('重新查询'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadData,
              color: ShunShiColors.primary,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildCurrentPlanBanner(),
                    const SizedBox(height: 20),
                    _buildPlans(),
                    const SizedBox(height: 24),
                    _buildBenefits(),
                    const SizedBox(height: 20),
                    _buildFAQ(),
                    if (_orderMessage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: ShunShiColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: ShunShiColors.primary.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: ShunShiColors.primary,
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _orderMessage!,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: ShunShiColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Text(
            '支付安全由支付宝/微信支付提供保障',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: ShunShiColors.textTertiary),
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentPlanBanner() {
    final planId = _currentStatus?.planId ?? 'free';
    final isActive = _currentStatus?.isActive ?? false;
    final expired = _currentStatus?.expired ?? false;
    final days = _currentStatus?.dayRemaining ?? 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: planId == 'free'
              ? [const Color(0xFF8B7355), const Color(0xFF6B5344)]
              : [ShunShiColors.primary, const Color(0xFF2D7A4A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        image: DecorationImage(
          image: const AssetImage('assets/images/wellness/ss_hero_member.webp'),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(
            (planId == 'free' ? const Color(0xFF3F3328) : const Color(0xFF0F3320)).withValues(alpha: 0.62),
            BlendMode.srcATop),
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  expired
                      ? '已过期'
                      : (isActive && planId != 'free' ? '会员有效' : '免费版'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Spacer(),
              if (isActive && days > 0)
                Text(
                  '$days 天剩余',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFE4C285),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _currentStatus?.headline ?? '免费版',
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _getPlanSubtitle(planId),
            style: const TextStyle(fontSize: 13, color: Colors.white70),
          ),
          if (planId != 'free' && isActive) ...[
            const SizedBox(height: 10),
            _buildFeatureRow('basic_chat', '每日 AI 对话（次数见套餐说明）'),
            _buildFeatureRow('today_plan', '今日计划'),
          ],
        ],
      ),
    );
  }

  Widget _buildFeatureRow(String key, String label) {
    final available = _currentStatus?.features[key] ?? false;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(
            Icons.check_circle,
            color: available ? const Color(0xFFE4C285) : Colors.white30,
            size: 14,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: available ? Colors.white : Colors.white30,
            ),
          ),
        ],
      ),
    );
  }

  String _getPlanSubtitle(String planId) {
    switch (planId) {
      case 'free':
        return '基础功能，满足日常养生需求';
      case 'yangxin':
        return '每天 100 次对话 + 今日计划';
      case 'yiyang':
        return '每天 200 次对话 + 今日计划';
      case 'jiahe':
        return '家庭共享（最多 3 人，含你自己）';
      default:
        return '';
    }
  }

  bool _matchesBilling(SubscriptionPlan plan) {
    final period = (plan.period ?? '').toLowerCase();
    if (period.isEmpty) return true;
    if (_yearly) return period == 'year' || period == 'yearly';
    return period == 'month' || period == 'monthly' || period == 'day';
  }

  Widget _buildBillingToggle() {
    Widget chip(String label, bool yearly) {
      final selected = _yearly == yearly;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _yearly = yearly),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? ShunShiColors.primary : ShunShiColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? ShunShiColors.primary : ShunShiColors.borderGhost,
              ),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : ShunShiColors.textPrimary,
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        chip('按月付', false),
        const SizedBox(width: 8),
        chip('按年付（享 10 个月优惠）', true),
      ],
    );
  }

  Widget _buildFreeTierCard() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ShunShiColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ShunShiColors.borderGhost),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('免费版', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          SizedBox(height: 4),
          Text('¥0', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          SizedBox(height: 4),
          Text('每天 20 次对话，基础养生内容', style: TextStyle(fontSize: 12.5, height: 1.55, letterSpacing: 0.2)),
        ],
      ),
    );
  }

  Widget _buildCompareTable() {
    const rows = [
      ['档位', '免费版', '养心版', '颐养版', '家和版'],
      ['月付', '¥0', '¥28', '¥68', '¥128'],
      ['年付', '¥0', '¥280', '¥680', '¥1280'],
      ['对话', '每天20次', '每天100次', '每天200次', '每天200次'],
      ['今日计划', '—', '有', '有', '有'],
      ['家庭共享', '—', '—', '—', '最多3人'],
    ];
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8, bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ShunShiColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ShunShiColors.borderGhost),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('四档权益对比', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.45)),
          const SizedBox(height: 10),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  for (var i = 0; i < row.length; i++)
                    Expanded(
                      // 首列是行标题，略窄；四个档位列等宽，并留出左右间距，
                      // 「每天200次」这类较长文字不会和相邻列挤在一起。
                      flex: i == 0 ? 4 : 5,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: i == 0 ? Alignment.centerLeft : Alignment.center,
                          child: Text(
                            row[i],
                            maxLines: 1,
                            softWrap: false,
                            textAlign: i == 0 ? TextAlign.left : TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: row.first == '档位' ? FontWeight.w600 : FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPlans() {
    final plans = _plans.where((p) => p.id != 'free' && _matchesBilling(p)).toList();
    if (plans.isEmpty) {
      return const Text('暂无可购买套餐，请稍后刷新');
    }
    final recommended = plans.firstWhere(
      (p) => p.isRecommended || (p.tier ?? p.id).contains('yiyang'),
      orElse: () => plans.first,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '选择您的会员方案',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary(context),
          ),
        ),
        const SizedBox(height: 12),
        _buildBillingToggle(),
        const SizedBox(height: 12),
        _buildFreeTierCard(),
        _buildCompareTable(),
        const SizedBox(height: 12),

        // Recommended 年度 plan
        GestureDetector(
          onTap: () => _purchase(recommended),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: ShunShiColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ShunShiColors.primary, width: 2),
              boxShadow: [
                BoxShadow(
                  color: ShunShiColors.primary.withValues(alpha: 0.1),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: ShunShiColors.primary,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        '推荐方案',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE4C285).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '支付前确认',
                        style: TextStyle(
                          fontSize: 12,
                          color: ShunShiColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  recommended.name,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: ShunShiColors.textPrimary,
                  ),
                ),
                Text(
                  '购买周期：${recommended.periodName ?? "以订单为准"}',
                  style: TextStyle(
                    fontSize: 12,
                    color: ShunShiColors.textTertiary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      recommended.priceDisplay,
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.bold,
                        color: ShunShiColors.primary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '/${recommended.periodName ?? "期"}',
                        style: TextStyle(
                          fontSize: 13,
                          color: ShunShiColors.textTertiary,
                        ),
                      ),
                    ),
                    const Spacer(),
                    _buildPurchaseButton(recommended),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Stack all returned SKUs so a larger catalog remains readable on phones.
        for (final plan in plans.where((p) => p.id != recommended.id))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildPlanCard(plan),
          ),
      ],
    );
  }

  Widget _buildPlanCard(SubscriptionPlan plan) {
    final isSelected = _currentStatus?.planId == (plan.tier ?? plan.id);
    return GestureDetector(
      onTap: _purchasingPlanId != null ? null : () => _purchase(plan),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ShunShiColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? ShunShiColors.primary
                : ShunShiColors.borderGhost,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              plan.name,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: ShunShiColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              plan.priceCents > 0
                  ? '${plan.priceDisplay}/${plan.periodName ?? "期"}'
                  : '免费',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: ShunShiColors.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              plan.description,
              style: TextStyle(
                fontSize: 12.5,
                color: ShunShiColors.textTertiary,
                height: 1.4,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 14),
            _buildPurchaseButton(plan),
          ],
        ),
      ),
    );
  }

  Widget _buildPurchaseButton(SubscriptionPlan plan) {
    final isPurchasing = _purchasingPlanId == plan.id;
    final isCurrent =
        _currentStatus?.planId == (plan.tier ?? plan.id) &&
        _currentStatus?.isActive == true;

    if (isCurrent) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: ShunShiColors.textTertiary.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          '当前',
          style: TextStyle(fontSize: 12, color: ShunShiColors.textTertiary),
        ),
      );
    }
    if (isPurchasing) {
      return const SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: ShunShiColors.primary,
        ),
      );
    }
    return GestureDetector(
      onTap: _purchasingPlanId != null ? null : () => _purchase(plan),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: ShunShiColors.primary,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          (_currentStatus?.expired ?? false) ? '续费' : '开通',
          style: const TextStyle(
            fontSize: 12,
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildBenefits() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '尊享权益',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: ShunShiColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        const Text('草稿，待主人定', style: TextStyle(fontSize: 12, color: Color(0xFF8A7340))),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFBF6EA),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE4D3A5)),
          ),
          child: const Row(
            children: [
              Icon(Icons.workspace_premium_outlined, color: Color(0xFF8A7340)),
              SizedBox(width: 10),
              Expanded(
                child: Text('尊享健康洞察', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF5C4A28))),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const ImageBenefitTile(
          asset: 'assets/images/wellness/ss_ben_ai.webp',
          title: 'AI 个性化方案',
          desc: '按节气安排当天作息。',
        ),
        const ImageBenefitTile(
          asset: 'assets/images/wellness/ss_ben_library.webp',
          title: '完整内容库',
          desc: '食养、作息与节气内容。',
        ),
        const ImageBenefitTile(
          asset: 'assets/images/wellness/ss_ben_audio.webp',
          title: '已上架音频',
          desc: '只播放当前已经上架的音频。',
        ),
        const SizedBox(height: 8),
        Text(
          '当前支付宝方案为单次购买，不自动续费；支付前会再次展示金额与订单信息。',
          style: TextStyle(
            fontSize: 13,
            color: ShunShiColors.textTertiary,
            height: 1.6,
          ),
        ),
      ],
    );
  }


  Widget _buildFAQ() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ShunShiColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.help_outline, color: ShunShiColors.textTertiary, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '当前是单次购买，不会自动续费。',
              style: TextStyle(
                fontSize: 14,
                color: ShunShiColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

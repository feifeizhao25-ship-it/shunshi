import 'package:flutter/material.dart';
import '../../../data/network/api_client.dart';
import '../../../data/models/subscription.dart';
import '../../../data/services/store_service.dart';
import '../../../design_system/app_colors.dart';
import '../../widgets/illustrated_widgets.dart';

class SubscriptionPageV2 extends StatefulWidget {
  const SubscriptionPageV2({
    super.key,
    this.loadStatus,
    this.loadPrices,
    this.loadFallbackPrices,
    this.purchase,
    this.restore,
  });
  final Future<UserSubscriptionStatus> Function()? loadStatus;
  final Future<Map<String, String>> Function()? loadPrices;
  final Future<Map<String, String>> Function()? loadFallbackPrices;
  final Future<bool> Function(String)? purchase;
  final Future<RestoreResult> Function()? restore;
  @override
  State<SubscriptionPageV2> createState() => _SubscriptionPageV2State();
}

class _SubscriptionPageV2State extends State<SubscriptionPageV2>
    with WidgetsBindingObserver {
  static const _monthlyPlans = {
    'yangxin_monthly': '养心版·月付',
    'yiyang_monthly': '颐养版·月付',
    'jiahe_monthly': '家和版·月付',
  };
  static const _yearlyPlans = {
    'yangxin_yearly': '养心版·年付',
    'yiyang_yearly': '颐养版·年付',
    'jiahe_yearly': '家和版·年付',
  };
  static const fallbackReferencePrices = {
    'yangxin_monthly': '¥28/月',
    'yangxin_yearly': '¥280/年',
    'yiyang_monthly': '¥68/月',
    'yiyang_yearly': '¥680/年',
    'jiahe_monthly': '¥128/月',
    'jiahe_yearly': '¥1280/年',
  };
  UserSubscriptionStatus? _status;
  Map<String, String> _prices = {};
  Map<String, String> _fallbackPrices = fallbackReferencePrices;
  bool _usingStorePrices = false;
  bool _loading = true, _busy = false;
  bool _yearly = true;
  String? _error, _notice;
  String _selected = 'yiyang_yearly';
  int _generation = 0;

  Map<String, String> get _plans => _yearly ? _yearlyPlans : _monthlyPlans;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reload();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reload();
  }

  Future<UserSubscriptionStatus> _fetchStatus() async {
    final body = (await ApiClient().get('/api/v1/subscription/status')).data;
    if (body is! Map || body['success'] != true || body['data'] is! Map) {
      throw StateError('会员状态响应无效');
    }
    return UserSubscriptionStatus.fromJson(
      Map<String, dynamic>.from(body['data']),
    );
  }

  Future<Map<String, String>> _fetchPrices() async {
    final store = StoreService();
    await store.refreshProducts();
    return {
      for (final id in {..._monthlyPlans.keys, ..._yearlyPlans.keys})
        if (store.getProductDetails(id) != null)
          id: store.getProductDetails(id)!.price,
    };
  }

  Future<Map<String, String>> _fetchFallbackPrices() async {
    try {
      final body = (await ApiClient().get('/api/v1/subscription/plans')).data;
      final data = body is Map ? body['data'] : null;
      final plans = data is Map ? data['plans'] ?? data['items'] ?? data : data;
      final out = Map<String, String>.from(fallbackReferencePrices);
      if (plans is List) {
        for (final raw in plans.whereType<Map>()) {
          final id = (raw['id'] ?? raw['plan_id'] ?? '').toString();
          final monthly = raw['price'] ?? raw['price_monthly'];
          final yearly = raw['price_yearly'];
          if (id == 'yangxin' || id.contains('yangxin')) {
            if (monthly != null) out['yangxin_monthly'] = '¥$monthly/月';
            if (yearly != null) out['yangxin_yearly'] = '¥$yearly/年';
          }
          if (id == 'yiyang' || id.contains('yiyang')) {
            if (monthly != null) out['yiyang_monthly'] = '¥$monthly/月';
            if (yearly != null) out['yiyang_yearly'] = '¥$yearly/年';
          }
          if (id == 'jiahe' || id.contains('jiahe')) {
            if (monthly != null) out['jiahe_monthly'] = '¥$monthly/月';
            if (yearly != null) out['jiahe_yearly'] = '¥$yearly/年';
          }
        }
      }
      return out;
    } catch (_) {
      return Map<String, String>.from(fallbackReferencePrices);
    }
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final status = await (widget.loadStatus ?? _fetchStatus)();
      Map<String, String> prices;
      try {
        prices = await (widget.loadPrices ?? _fetchPrices)();
      } catch (_) {
        prices = {};
      }
      var fallback = Map<String, String>.from(fallbackReferencePrices);
      if (prices.isEmpty) {
        try {
          fallback = await (widget.loadFallbackPrices ?? _fetchFallbackPrices)();
        } catch (_) {
          fallback = Map<String, String>.from(fallbackReferencePrices);
        }
      }
      if (!mounted || generation != _generation) return;
      setState(() {
        _status = status;
        _prices = prices;
        _fallbackPrices = fallback;
        _usingStorePrices = prices.isNotEmpty;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _status = null;
        _prices = {};
        _fallbackPrices = Map<String, String>.from(fallbackReferencePrices);
        _usingStorePrices = false;
        _loading = false;
        _error = '会员状态暂时无法查询，请检查网络后重试';
      });
    }
  }

  Future<void> _purchase() async {
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final launched = await (widget.purchase ?? StoreService().purchase)(
        _selected,
      );
      if (!mounted) return;
      setState(
        () => _notice = launched
            ? '购买请求已提交。完成支付后请刷新状态，以服务端核验结果为准。'
            : '未能发起购买，请稍后重试。',
      );
    } catch (_) {
      if (mounted) setState(() => _notice = '购买请求失败，请稍后重试。');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    setState(() {
      _busy = true;
      _notice = '已请求恢复购买。请等待商店返回记录，再刷新会员状态。';
    });
    try {
      final result =
          await (widget.restore ?? StoreService().restorePurchases)();
      if (!mounted) return;
      setState(() => _notice = result.message);
      if (mounted) await _reload();
    } catch (_) {
      if (mounted) setState(() => _notice = '恢复购买请求失败，请稍后重试。');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _billingChip(String label, bool yearly) {
    final selected = _yearly == yearly;
    return Expanded(
      child: GestureDetector(
        onTap: _busy
            ? null
            : () => setState(() {
                  _yearly = yearly;
                  _selected = yearly ? 'yiyang_yearly' : 'yiyang_monthly';
                }),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primaryContainerDeep(context)
                : AppColors.background(context),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.textSecondary(context)),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppColors.textSecondary(context),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final paid = _status?.isActive == true && _status?.planId != 'free';
    final expired = _status?.expired == true;
    final expiry = _status?.expiresAt?.toLocal();
    return Scaffold(
      backgroundColor: AppColors.background(context),
      appBar: AppBar(
        title: const Text('会员中心'),
        actions: [
          IconButton(
            tooltip: '刷新会员状态',
            onPressed: _loading ? null : _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.primaryContainerDeep(context),
              image: const DecorationImage(
                image: AssetImage('assets/images/wellness/ss_hero_member.webp'),
                fit: BoxFit.cover,
                colorFilter: ColorFilter.mode(Color(0x9E0F3320), BlendMode.srcATop),
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('当前会员状态', style: TextStyle(color: Colors.white70)),
                const SizedBox(height: 10),
                Text(
                  _loading
                      ? '正在查询…'
                      : _error != null
                      ? '暂时无法查询'
                      : expired
                      ? _status!.headline
                      : paid
                      ? _status!.planName
                      : '免费版',
                  style: const TextStyle(
                    fontSize: 26,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  paid && !_loading && _error == null && expiry != null
                      ? '有效期至 ${expiry.year}年${expiry.month}月${expiry.day}日'
                      : '会员权益以服务端确认结果为准',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(_error!),
            ),
            OutlinedButton(onPressed: _reload, child: const Text('重新查询')),
          ],
          const SizedBox(height: 24),
          const Text(
            '选择适合您的套餐',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _billingChip('按月付', false),
              const SizedBox(width: 8),
              _billingChip('按年付（享 10 个月优惠）', true),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              key: const Key('plan-option-free'),
              title: const Text('免费版'),
              subtitle: const Text('¥0 · 每天 20 次对话，基础养生内容'),
              // 单选只看当前选择，不再用「当前是免费会员」来点亮，避免与所选套餐同时选中。
              trailing: Icon(
                _selected == 'free'
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
              ),
              onTap: _busy
                  ? null
                  : () => setState(() => _selected = 'free'),
            ),
          ),
          for (final plan in _plans.entries)
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                title: Text(plan.value),
                subtitle: Text(
                  _prices[plan.key] ??
                      _fallbackPrices[plan.key] ??
                      fallbackReferencePrices[plan.key] ??
                      '¥--',
                ),
                trailing: Icon(
                  _selected == plan.key
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                ),
                onTap: _busy || _loading
                    ? null
                    : () => setState(() => _selected = plan.key),
              ),
            ),
          const SizedBox(height: 8),
          const Text('四档权益对比', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          const _PlanCompareMatrix(),
          const SizedBox(height: 8),
          if (!_loading && !_usingStorePrices) ...[
            const SizedBox(height: 8),
            Text(
              '以上为参考价，最终以 App Store 结算价为准。商店价格暂未返回时仍可查看套餐，购买需等商店返回商品后再确认。',
              key: const Key('membership-price-fallback-hint'),
              style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.textSecondary(context)),
            ),
          ],
          const SizedBox(height: 20),
          const Text('草稿，待主人定', style: TextStyle(fontSize: 12, color: Color(0xFF8A7340))),
          const SizedBox(height: 8),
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
                Expanded(child: Text('尊享健康洞察', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF5C4A28)))),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text('会员权益', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          const ImageBenefitTile(
            asset: 'assets/images/wellness/ss_ben_ai.webp',
            title: 'AI 个性化方案',
            desc: '按二十四节气安排当天作息，不是诊疗方案。',
          ),
          const ImageBenefitTile(
            asset: 'assets/images/wellness/ss_ben_library.webp',
            title: '完整内容库',
            desc: '解锁当前已上架并持续更新的食养、作息与节气内容。',
          ),
          const ImageBenefitTile(
            asset: 'assets/images/wellness/ss_ben_audio.webp',
            title: '已上架音频',
            desc: '只播放当前已经上架的音频。',
          ),
          const SizedBox(height: 12),
          Text(
            '价格由苹果商店提供，金额、订阅周期及续订条件请在购买确认页核对。您可在苹果账户的订阅设置中管理订阅。',
            style: TextStyle(height: 1.6, color: AppColors.textSecondary(context)),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed:
                _busy ||
                    _loading ||
                    _error != null ||
                    !_prices.containsKey(_selected)
                ? null
                : _purchase,
            child: Text(_busy ? '正在处理…' : (expired ? '续费' : '前往商店确认购买')),
          ),
          OutlinedButton(
            onPressed: _busy || _loading ? null : _restore,
            child: const Text('恢复购买'),
          ),
          if (_notice != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(_notice!, style: const TextStyle(height: 1.6)),
            ),
          const SizedBox(height: 12),
          Text(
            '更换设备后，请使用原购买所用的苹果账户恢复购买。未完成核验的订单不会在本页显示为已开通。',
            style: TextStyle(height: 1.6, color: AppColors.textSecondary(context)),
          ),
        ],
      ),
    );
  }
}

/// P2-2：四档权益对比改为分层矩阵。价格与权益文字沿用原有内容，不新增或改写价格。
class _PlanCompareMatrix extends StatelessWidget {
  const _PlanCompareMatrix();

  static const _plans = [
    _PlanColumn('免费版', '¥0', '¥0', '每天 20 次', '—', '—'),
    _PlanColumn('养心版', '¥28/月', '¥280/年', '每天 100 次', '有', '—'),
    _PlanColumn('颐养版', '¥68/月', '¥680/年', '每天 200 次', '有', '—'),
    _PlanColumn('家和版', '¥128/月', '¥1280/年', '每天 200 次', '—', '最多 3 人'),
  ];

  @override
  Widget build(BuildContext context) {
    final border = AppColors.textTertiary(context).withValues(alpha: 0.18);
    return Container(
      key: const Key('plan-compare-matrix'),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _row(
            context,
            label: '档位',
            values: [for (final p in _plans) p.name],
            header: true,
          ),
          _row(context, label: '月付', values: [for (final p in _plans) p.monthly]),
          _row(context, label: '年付', values: [for (final p in _plans) p.yearly]),
          _row(context, label: '对话', values: [for (final p in _plans) p.chats]),
          _row(context, label: '今日计划', values: [for (final p in _plans) p.plan]),
          _row(
            context,
            label: '家人共享',
            values: [for (final p in _plans) p.family],
            last: true,
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            color: AppColors.background(context),
            child: Text(
              '家和版家庭共享最多 3 人（含你自己）。',
              style: TextStyle(
                fontSize: 11,
                height: 1.45,
                color: AppColors.textSecondary(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    required String label,
    required List<String> values,
    bool header = false,
    bool last = false,
  }) {
    final line = AppColors.textTertiary(context).withValues(alpha: 0.14);
    return Container(
      decoration: BoxDecoration(
        color: header
            ? AppColors.primary(context).withValues(alpha: 0.08)
            : Colors.transparent,
        border: last ? null : Border(bottom: BorderSide(color: line)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      child: Row(
        children: [
          SizedBox(
            width: 58,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary(context),
              ),
            ),
          ),
          for (final v in values)
            Expanded(
              child: Text(
                v,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: header ? 12.5 : 12,
                  height: 1.35,
                  fontWeight: header ? FontWeight.w700 : FontWeight.w500,
                  color: header
                      ? AppColors.primary(context)
                      : AppColors.textPrimary(context),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PlanColumn {
  const _PlanColumn(
    this.name,
    this.monthly,
    this.yearly,
    this.chats,
    this.plan,
    this.family,
  );
  final String name;
  final String monthly;
  final String yearly;
  final String chats;
  final String plan;
  final String family;
}

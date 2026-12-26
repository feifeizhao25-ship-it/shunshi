import '../../../core/router/safe_pop.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../data/network/api_client.dart';
import '../../../data/models/family_relation.dart';
import '../../../data/services/family_api.dart';
import '../../../design_system/theme.dart';
import '../../widgets/cn_back_button.dart';
import '../home/elder_home_text.dart';

/// 家庭主页 — 隐私优先，仅显示状态级别信息
class FamilyHomePage extends StatefulWidget {
  const FamilyHomePage({super.key});

  @override
  State<FamilyHomePage> createState() => _FamilyHomePageState();
}

class _FamilyHomePageState extends State<FamilyHomePage> {
  List<Map<String, dynamic>> _members = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    try {
      final api = ApiClient();
      final res = await api.get('/api/v1/family/');
      final body = familyBody(res.data);
      final members = [
        for (final raw in body['members'] as List)
          if (raw is Map) Map<String, dynamic>.from(raw),
      ];
      if (!mounted) return;
      setState(() {
        _members = members;
        _loading = false;
      });
      return;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _members = [];
      _loading = false;
    });
  }

  String _statusEmoji(String status) {
    switch (status) {
      case 'stable': return '🟢';
      case 'tired': return '🟡';
      case 'attention': return '🔴';
      default: return '🟢';
    }
  }

  String _statusText(String status) {
    switch (status) {
      case 'stable': return '平稳';
      case 'tired': return '有点累';
      case 'attention': return '建议联系';
      default: return '平稳';
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'stable': return ShunShiColors.success;
      case 'tired': return ShunShiColors.warning;
      case 'attention': return ShunShiColors.error;
      default: return ShunShiColors.success;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? ShunShiColors.darkBackground : ShunShiColors.background;

    return ElderModeHost(
      child: Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        leading: CnBackButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => safePop(context),
        ),
        title: const Text('我的家人',
            style: TextStyle(fontFamily: ShunShiTypography.serifFamily)),
        actions: [
          IconButton(
            tooltip: '邀请家人',
            icon: const Icon(Icons.person_add_rounded, size: 22),
            onPressed: () => context.push('/family-invite'),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: ShunShiColors.primary))
          : RefreshIndicator(
              color: ShunShiColors.primary,
              onRefresh: _loadMembers,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  // Add member button
                  GestureDetector(
                    onTap: () => context.push('/family-invite'),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: ShunShiColors.primary.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: ShunShiColors.primary.withValues(alpha: 0.15)),
                      ),
                      child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.person_add_rounded, size: 20, color: ShunShiColors.primary),
                        SizedBox(width: 8),
                        Text('邀请家人加入', style: TextStyle(fontSize: 15,
                            color: ShunShiColors.primary, fontWeight: FontWeight.w500)),
                      ]),
                    ),
                  ),

                  // Privacy notice
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: ShunShiColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(children: [
                      Icon(Icons.shield_outlined, size: 16, color: ShunShiColors.textTertiary),
                      SizedBox(width: 8),
                      Expanded(child: Text('隐私保护：仅共享状态级别信息，不会暴露详细数据',
                          style: TextStyle(fontSize: 12, color: ShunShiColors.textTertiary, height: 1.4))),
                    ]),
                  ),

                  // Member list
                  if (_members.isEmpty)
                    const Center(child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Text('还没有家庭成员。可以先添加一位家人，再按成员查看当季节气的饮食、作息和禁忌提醒。未开启家庭档时，人数上限仍按权益注册表执行，含购买者共 3 人。', textAlign: TextAlign.center, style: TextStyle(color: ShunShiColors.textTertiary, fontSize: 15, height: 1.5)),
                    ))
                  else
                    ..._members.map((m) => _buildMemberCard(m)),
                ],
              ),
            ),
      ),
    );
  }

  Widget _buildMemberCard(Map<String, dynamic> m) {
    final status = m['status'] ?? 'stable';
    return GestureDetector(
      onTap: () => context.push('/family-member/${m['id']}'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ShunShiColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: ShunShiColors.textTertiary.withValues(alpha: 0.15)),
        ),
        child: Row(children: [
          // Avatar
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(
              color: ShunShiColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(child: Text(m['avatar'] ?? '👤', style: const TextStyle(fontSize: 22))),
          ),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m['name'] ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600,
                color: ShunShiColors.textPrimary)),
            const SizedBox(height: 2),
            Text('${familyRelationLabel(m['relation'])} · ${_statusText(status)}',
                style: TextStyle(fontSize: 13, color: _statusColor(status))),
          ])),
          Text(_statusEmoji(status), style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right, size: 18, color: ShunShiColors.textTertiary),
        ]),
      ),
    );
  }
}

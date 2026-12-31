import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/auth_copy.dart';
import '../../../data/network/session.dart';
import '../../../design_system/app_colors.dart';
import '../../../core/network/domestic_headers.dart';
import '../../../core/router/safe_pop.dart';
import '../../widgets/cn_back_button.dart';

class ConstitutionTimelinePage extends StatefulWidget {
  const ConstitutionTimelinePage({super.key, this.client});

  final Dio? client;

  @override
  State<ConstitutionTimelinePage> createState() => _ConstitutionTimelinePageState();
}

class _ConstitutionTimelinePageState extends State<ConstitutionTimelinePage> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;

  Dio get _dio =>
      widget.client ??
      withDomesticHeaders(Dio(BaseOptions(
        baseUrl: normalizeApiBaseUrl(AppConfig.apiBaseUrl),
        connectTimeout: const Duration(seconds: 8),
      )));

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = await ensureSessionToken(_dio);
      final res = await _dio.get(
        '/api/v1/constitution/timeline',
        options: Options(headers: {if (token != null) 'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      setState(() {
        _data = res.data is Map && res.data['data'] is Map ? Map<String, dynamic>.from(res.data['data'] as Map) : null;
        _loading = false;
        if (_data == null) _error = '时间线暂时加载不出来，请稍后重试。';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = friendlyApiError(error, fallback: '时间线暂时加载不出来，请稍后重试。');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('体质变化时间线'),
        leading: CnBackButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => safePop(context),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, key: const Key('timeline-error')))
              : _buildBody(),
    );
  }

  Widget _buildBody() {
    final data = _data ?? {};
    final items = (data['items'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    if (data['empty'] == true || items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          key: const Key('timeline-empty'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(data['empty_title']?.toString() ?? '还没有自测记录', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(data['empty_message']?.toString() ?? '完成至少一次生活习惯自测后，这里会显示你自己的记录。没有历史时不会展示示例结果。'),
            const SizedBox(height: 16),
            Text(data['disclaimer']?.toString() ?? '仅供参考，不构成医疗诊断'),
          ],
        ),
      );
    }
    final comparison = data['comparison'] is Map ? Map<String, dynamic>.from(data['comparison'] as Map) : null;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(data['source']?.toString() ?? '结果来自你本人提交的生活习惯自测记录。', style: TextStyle(fontSize: 13, color: AppColors.textSecondary(context))),
        const SizedBox(height: 8),
        Text(data['disclaimer']?.toString() ?? '仅供参考，不构成医疗诊断', key: const Key('timeline-disclaimer')),
        const SizedBox(height: 16),
        if (comparison != null) ...[
          Text('前后对比', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
          const SizedBox(height: 8),
          Text(comparison['summary']?.toString() ?? '', key: const Key('timeline-compare')),
          const SizedBox(height: 16),
        ] else
          Text(data['need_more_message']?.toString() ?? '再完成一次自测后，可以查看前后对比。'),
        const SizedBox(height: 8),
        Text(data['status_overlay_message']?.toString() ?? '时间线可以叠上同期睡眠、心情和精力。没有记录时保持空态。', key: const Key('timeline-status-overlay'), style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary(context))),
        const SizedBox(height: 12),
        ...items.map((item) {
          final status = item['status'] is Map ? Map<String, dynamic>.from(item['status'] as Map) : <String, dynamic>{};
          return Container(
              key: Key('timeline-item-${item['result_id']}'),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.surface(context), borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item['primary_name']?.toString() ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                Text(item['created_at']?.toString() ?? '', style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
                const SizedBox(height: 4),
                Text(item['source']?.toString() ?? '', style: const TextStyle(fontSize: 12)),
                Text(item['disclaimer']?.toString() ?? '仅供参考，不构成医疗诊断', style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 6),
                Text(
                  status['empty'] == true
                      ? (status['empty_message']?.toString() ?? '这次自测前后还没有睡眠、心情或精力记录。没有记录时不展示示例状态。')
                      : (status['summary']?.toString() ?? ''),
                  key: Key('timeline-status-${item['result_id']}'),
                  style: TextStyle(fontSize: 12, height: 1.4, color: AppColors.textSecondary(context)),
                ),
              ]),
            );
        }),
      ],
    );
  }
}

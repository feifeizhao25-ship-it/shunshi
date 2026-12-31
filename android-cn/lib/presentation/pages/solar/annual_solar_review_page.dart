import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/auth_copy.dart';
import '../../../data/network/session.dart';
import '../../../data/services/tts_player_service.dart';
import '../../../design_system/app_colors.dart';
import '../home/elder_home_text.dart';
import '../../../core/network/domestic_headers.dart';
import '../../../core/router/safe_pop.dart';
import '../../widgets/cn_back_button.dart';

/// 年度节气回顾：只汇总用户自己记下的节气、小事和状态。
class AnnualSolarReviewPage extends StatefulWidget {
  const AnnualSolarReviewPage({super.key, this.client, this.speech});

  final Dio? client;
  final SpeechPlayback? speech;

  @override
  State<AnnualSolarReviewPage> createState() => _AnnualSolarReviewPageState();
}

class _AnnualSolarReviewPageState extends State<AnnualSolarReviewPage> {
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
      String? token;
      try {
        token = await ensureSessionToken(_dio);
      } catch (_) {}
      final res = await _dio.get(
        '/api/v1/solar-companion/annual-review',
        options: Options(headers: {if (token != null) 'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      setState(() {
        _data = res.data is Map && res.data['data'] is Map ? Map<String, dynamic>.from(res.data['data'] as Map) : null;
        _loading = false;
        if (_data == null) _error = '年度回顾暂时加载不出来，请稍后重试。';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = friendlyApiError(error, fallback: '年度回顾暂时加载不出来，请稍后重试。');
      });
    }
  }

  Future<void> _speak() async {
    final text = _data?['speak_text']?.toString() ?? '';
    if (text.trim().isEmpty) return;
    final speech = widget.speech ?? TtsPlayerService();
    await speech.speak(text, key: 'annual-review');
  }

  @override
  Widget build(BuildContext context) {
    return ElderModeHost(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('年度节气回顾'),
          leading: CnBackButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => safePop(context),
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!, key: const Key('annual-error')))
                : _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    final data = _data ?? {};
    if (data['empty'] == true) {
      return ListView(
        key: const Key('annual-empty'),
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                'assets/images/wellness/shunshi_empty_state.jpg',
                width: 220,
                height: 165,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox(width: 220, height: 165),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(data['empty_title']?.toString() ?? '还没有可回顾的节气记录', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary(context))),
          const SizedBox(height: 8),
          Text(data['empty_message']?.toString() ?? '年度回顾只汇总你真正记下的内容，不会补写示例，也不会画出示例曲线。', style: TextStyle(fontSize: 14, height: 1.6, color: AppColors.textSecondary(context))),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => context.go('/solar'), child: const Text('去记下今天的节气小事')),
          const SizedBox(height: 12),
          Text(data['disclaimer']?.toString() ?? '以上内容仅供日常生活参考，不构成医疗诊断。', style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
        ],
      );
    }
    final terms = (data['terms'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        Text(data['title']?.toString() ?? '年度节气回顾', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textPrimary(context))),
        const SizedBox(height: 8),
        Text(data['summary']?.toString() ?? '', key: const Key('annual-summary'), style: TextStyle(fontSize: 14, height: 1.6, color: AppColors.textSecondary(context))),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(key: const Key('annual-speak'), onPressed: _speak, child: const Text('语音播报')),
        ),
        if (data['status_empty'] == true) ...[
          const SizedBox(height: 8),
          Text(data['status_empty_message']?.toString() ?? '这一年还没有睡眠、心情或精力记录。没有记录时不展示示例分数。', key: const Key('annual-status-empty'), style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary(context))),
        ],
        const SizedBox(height: 16),
        ...terms.map((item) => Container(
              key: Key('annual-term-${item['term']}'),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.surface(context), borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item['term']?.toString() ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text('记下 ${item['checkin_count'] ?? 0} 次节气小事', style: TextStyle(fontSize: 13, color: AppColors.textSecondary(context))),
                if ((item['completed_labels'] as List?)?.isNotEmpty == true)
                  Text('做到了：${(item['completed_labels'] as List).join('、')}', style: TextStyle(fontSize: 13, color: AppColors.textSecondary(context))),
                const SizedBox(height: 4),
                Text(
                  item['status_empty'] == true
                      ? '这个节气还没有睡眠、心情或精力记录。'
                      : (item['status_summary']?.toString() ?? ''),
                  style: TextStyle(fontSize: 12, height: 1.4, color: AppColors.textTertiary(context)),
                ),
              ]),
            )),
        const SizedBox(height: 8),
        Text(data['source']?.toString() ?? '回顾只汇总你自己的节气打卡、日记和每日状态记录。', style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
        Text(data['disclaimer']?.toString() ?? '以上内容仅供日常生活参考，不构成医疗诊断。', style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
      ],
    );
  }
}

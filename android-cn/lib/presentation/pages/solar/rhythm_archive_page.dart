import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/auth_copy.dart';
import '../../../core/network/domestic_headers.dart';
import '../../../core/router/safe_pop.dart';
import '../../../data/models/share_poster_payload.dart';
import '../../../data/network/session.dart';
import '../../../data/services/tts_player_service.dart';
import '../../../design_system/app_colors.dart';
import '../../widgets/share_poster_sheet.dart';
import '../home/elder_home_text.dart';

/// 个人节律档案：只汇总用户自己的打卡、状态、体质与上一节气对照。
class RhythmArchivePage extends StatefulWidget {
  const RhythmArchivePage({super.key, this.client, this.speech});

  final Dio? client;
  final SpeechPlayback? speech;

  @override
  State<RhythmArchivePage> createState() => _RhythmArchivePageState();
}

class _RhythmArchivePageState extends State<RhythmArchivePage> {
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
        '/api/v1/solar-companion/rhythm-archive',
        options: Options(headers: {if (token != null) 'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      setState(() {
        _data = res.data is Map && res.data['data'] is Map ? Map<String, dynamic>.from(res.data['data'] as Map) : null;
        _loading = false;
        if (_data == null) _error = '节律档案暂时加载不出来，请稍后重试。';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = friendlyApiError(error, fallback: '节律档案暂时加载不出来，请稍后重试。');
      });
    }
  }

  Future<void> _speak() async {
    final text = _data?['speak_text']?.toString() ?? '';
    if (text.trim().isEmpty) return;
    final speech = widget.speech ?? TtsPlayerService();
    await speech.speak(text, key: 'rhythm-archive');
  }

  Future<void> _share() async {
    final review = _data?['review'] is Map ? Map<String, dynamic>.from(_data!['review'] as Map) : _data;
    final payload = SharePosterPayload.fromReview(review: review);
    await SharePosterSheet.show(context, payload);
  }

  @override
  Widget build(BuildContext context) {
    return ElderModeHost(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('个人节律档案'),
          leading: IconButton(
            tooltip: '返回',
            icon: const Icon(Icons.arrow_back),
            onPressed: () => safePop(context),
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, key: const Key('archive-error'), textAlign: TextAlign.center),
                          if (_error == kPleaseLogin) ...[
                            const SizedBox(height: 12),
                            FilledButton(onPressed: () => context.go('/login'), child: const Text('去登录')),
                          ],
                        ],
                      ),
                    ),
                  )
                : _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    final data = _data ?? {};
    if (data['empty'] == true) {
      return ListView(
        key: const Key('archive-empty'),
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
          Text(data['empty_title']?.toString() ?? '还没有个人节律档案', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary(context))),
          const SizedBox(height: 8),
          Text(data['empty_message']?.toString() ?? '档案只汇总你真正记下的内容，不会补写示例。', style: TextStyle(fontSize: 14, height: 1.6, color: AppColors.textSecondary(context))),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => context.go('/solar'), child: Text(data['guide_first_record']?.toString() ?? '去记下今天的一件小事')),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () => context.go('/today'), child: Text(data['guide_status']?.toString() ?? '去记下今天的睡眠、心情或精力')),
          const SizedBox(height: 12),
          Text(data['disclaimer']?.toString() ?? '以上内容仅供日常生活参考，不构成医疗诊断。', style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
        ],
      );
    }
    final previous = data['previous_term'] is Map ? Map<String, dynamic>.from(data['previous_term'] as Map) : <String, dynamic>{};
    final milestones = (data['milestones'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        Text(_archiveSummaryText(data, previous), key: const Key('archive-summary'), style: TextStyle(fontSize: 14, height: 1.6, color: AppColors.textSecondary(context))),
        const SizedBox(height: 12),
        Text('体质档案：${data['constitution_label'] ?? '还没有体质自测记录'}', style: TextStyle(fontSize: 14, color: AppColors.textPrimary(context))),
        if ((data['city']?.toString() ?? '').isNotEmpty)
          Text('所在地区：${data['city']}', style: TextStyle(fontSize: 13, color: AppColors.textSecondary(context))),
        const SizedBox(height: 8),
        Text(data['streak_label']?.toString() ?? '还没有连续记录', key: const Key('archive-streak'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
        const SizedBox(height: 12),
        if (data['status_empty'] == true)
          Text(data['status_empty_message']?.toString() ?? '还没有睡眠、心情或精力记录。', key: const Key('archive-status-empty'), style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary(context)))
        else
          Text('本节气状态来自你自己的日记和每日打卡。', style: TextStyle(fontSize: 13, color: AppColors.textSecondary(context))),
        const SizedBox(height: 12),
        Text(
          previous['can_compare'] == true
              ? (previous['summary']?.toString() ?? '')
              : (previous['empty_message']?.toString() ?? previous['need_more_message']?.toString() ?? '上一节气还没有可对照的真实记录。'),
          key: const Key('archive-previous'),
          style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary(context)),
        ),
        const SizedBox(height: 12),
        if (data['milestones_empty'] == true)
          Text(data['milestones_empty_message']?.toString() ?? '还没有达到节律里程碑。', key: const Key('archive-milestones-empty'), style: TextStyle(fontSize: 13, color: AppColors.textSecondary(context)))
        else
          ...milestones.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(item['title']?.toString() ?? '', style: TextStyle(fontSize: 13, color: AppColors.textPrimary(context))),
              )),
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton(key: const Key('archive-speak'), onPressed: _speak, child: const Text('语音播报')),
          OutlinedButton(key: const Key('archive-share'), onPressed: _share, child: const Text('生成分享海报')),
          TextButton(onPressed: () => context.push('/constitution-timeline'), child: const Text('体质时间线')),
        ]),
        const SizedBox(height: 12),
        Text(data['source']?.toString() ?? '档案只汇总你自己的记录。', style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
        Text(data['disclaimer']?.toString() ?? '以上内容仅供日常生活参考，不构成医疗诊断。', style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
      ],
    );
  }
}

/// 有上一节气对照时展示真实对比摘要；只有确实没有对照数据才保留「暂无对照」说明。
String archiveSummaryText(Map<String, dynamic> data, Map<String, dynamic> previous) {
  var summary = data['summary']?.toString() ?? '';
  final compare = previous['summary']?.toString() ?? '';
  if (previous['can_compare'] == true && compare.trim().isNotEmpty) {
    summary = summary
        .replaceAll('已经看到你记下的状态，但前后两段还凑不齐同一项分数，所以先列出真实记录，不做对照。继续记录几天后，这里会显示前后对比。', '')
        .replaceAll('已经列出你记下的状态，样本还不够做前后对照。', '')
        .trim();
    if (!summary.contains(compare)) {
      final prefix = summary.isEmpty || summary.endsWith('。') ? '' : '。';
      summary = '$summary$prefix与上一节气对照：$compare';
    }
  }
  return summary;
}

String _archiveSummaryText(Map<String, dynamic> data, Map<String, dynamic> previous) =>
    archiveSummaryText(data, previous);

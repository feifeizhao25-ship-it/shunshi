import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../data/models/home_widget_snapshot.dart';
import '../../../data/models/share_poster_payload.dart';
import '../../../data/network/session.dart';
import '../../../data/services/home_widget_bridge.dart';
import '../../../data/services/tts_player_service.dart';
import '../../../design_system/app_colors.dart';
import '../../widgets/share_poster_sheet.dart';

/// 节气页上的七日小计划、一键打卡和回看入口。
class SolarCompanionSection extends StatefulWidget {
  const SolarCompanionSection({super.key, this.client, this.speech});

  final Dio? client;
  final SpeechPlayback? speech;

  @override
  State<SolarCompanionSection> createState() => _SolarCompanionSectionState();
}

class _SolarCompanionSectionState extends State<SolarCompanionSection> {
  Map<String, dynamic>? _plan;
  Map<String, dynamic>? _review;
  String? _error;
  bool _busy = false;

  Dio get _dio =>
      widget.client ??
      Dio(BaseOptions(
        baseUrl: normalizeApiBaseUrl(AppConfig.apiBaseUrl),
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 15),
      ));

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<Options> _auth() async {
    try {
      final token = await ensureSessionToken(_dio);
      if (token == null) return Options();
      return Options(headers: {'Authorization': 'Bearer $token'});
    } catch (_) {
      return Options();
    }
  }

  Future<void> _load() async {
    try {
      final planRes = await _dio.get('/api/v1/solar-companion/plan', options: await _auth());
      Map<String, dynamic>? review;
      try {
        final reviewRes = await _dio.get('/api/v1/solar-companion/review', options: await _auth());
        if (reviewRes.data is Map && reviewRes.data['data'] is Map) {
          review = Map<String, dynamic>.from(reviewRes.data['data'] as Map);
        }
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _plan = planRes.data is Map && planRes.data['data'] is Map
            ? Map<String, dynamic>.from(planRes.data['data'] as Map)
            : null;
        _review = review;
        _error = _plan == null ? '节气小计划暂时加载不出来，请稍后重试。' : null;
      });
      final snapshot = HomeWidgetSnapshot.fromPlan(
        plan: _plan,
        checkinDates: ((_plan?['checked_dates'] as List?) ?? const []).map((e) => e.toString()).toList(),
        today: _plan?['today']?.toString() ?? DateTime.now().toIso8601String().substring(0, 10),
        signedIn: review != null,
      );
      HomeWidgetBridge(client: _dio).publish(snapshot);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = '节气小计划暂时加载不出来，请稍后重试。');
    }
  }

  Future<void> _checkin() async {
    setState(() => _busy = true);
    try {
      await _dio.post('/api/v1/solar-companion/checkin', data: {}, options: await _auth());
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('打卡没有完成，请稍后重试')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _speak({String? text, String key = 'solar-review'}) async {
    final spoken = (text ?? _review?['speak_text']?.toString() ?? '').trim();
    if (spoken.isEmpty) return;
    final speech = widget.speech ?? TtsPlayerService();
    final ok = await speech.speak(spoken, key: key);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(speech.errorMsg.isEmpty ? '语音播报暂不可用，请稍后再试' : speech.errorMsg)));
    }
  }

  String _planSpeakText() {
    final plan = _plan;
    if (plan == null) return '';
    final days = (plan['days'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    final today = days.isEmpty ? <String, dynamic>{} : days.first;
    return [
      '${plan['term'] ?? ''}七日小计划。',
      today['rest'],
      today['diet'],
      today['movement'],
      today['mood'],
      plan['disclaimer'] ?? '以上内容仅供日常生活参考，不构成医疗诊断。',
    ].where((item) => item != null && item.toString().trim().isNotEmpty).join();
  }

  Future<void> _share() async {
    try {
      final res = await _dio.get('/api/v1/solar-companion/share-card', options: await _auth());
      final data = res.data is Map && res.data['data'] is Map ? Map<String, dynamic>.from(res.data['data'] as Map) : <String, dynamic>{};
      final payload = SharePosterPayload.fromReview(review: _review, shareCard: data);
      if (!mounted) return;
      await SharePosterSheet.show(context, payload);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('分享卡片暂时生成不了，请稍后重试')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null && _plan == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
        child: Text(_error!, key: const Key('companion-error'), style: TextStyle(color: AppColors.textSecondary(context))),
      );
    }
    final plan = _plan;
    if (plan == null) return const SizedBox.shrink();
    final days = (plan['days'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    final today = days.isEmpty ? <String, dynamic>{} : days.first;
    final checked = plan['today_checked'] == true;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Container(
        key: const Key('solar-companion-card'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface(context),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('跟着节气过日子', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary(context))),
            const SizedBox(height: 6),
            Text(plan['positioning']?.toString() ?? '跟着节气过日子的自我管理陪伴', style: TextStyle(fontSize: 13, color: AppColors.textSecondary(context))),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: Text('${plan['term'] ?? ''}七日小计划', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context)))),
              IconButton(
                key: const Key('companion-speak-plan'),
                tooltip: '朗读七日小计划',
                onPressed: () => _speak(text: _planSpeakText(), key: 'solar-plan'),
                icon: const Icon(Icons.volume_up_outlined),
              ),
            ]),
            const SizedBox(height: 8),
            if (today.isNotEmpty) ...[
              Text(today['rest']?.toString() ?? '', style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary(context))),
              Text(today['diet']?.toString() ?? '', style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary(context))),
              Text(today['movement']?.toString() ?? '', style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary(context))),
              Text(today['mood']?.toString() ?? '', style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary(context))),
            ],
            const SizedBox(height: 8),
            ...days.skip(1).take(2).map((day) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('第${day['day']}天 · ${day['focus']}', style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
                )),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('companion-checkin'),
                onPressed: _busy || checked ? null : _checkin,
                child: Text(checked ? '今日已打卡' : '一键打卡'),
              ),
            ),
            if (_review != null) ...[
              const SizedBox(height: 16),
              Text(_review!['title']?.toString() ?? '这一节气我做到了什么', key: const Key('companion-review-title'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
              const SizedBox(height: 6),
              Text(_review!['summary']?.toString() ?? '', style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary(context))),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                OutlinedButton(key: const Key('companion-speak'), onPressed: () => _speak(), child: const Text('语音播报')),
                OutlinedButton(key: const Key('companion-share'), onPressed: _share, child: const Text('分享给家人')),
                TextButton(onPressed: () => context.push('/wellness-report'), child: const Text('查看回看卡')),
              ]),
            ],
            const SizedBox(height: 8),
            Text(plan['disclaimer']?.toString() ?? '以上内容仅供日常生活参考，不构成医疗诊断。', style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
            if (plan['ai_generated'] == true)
              const Text('【本内容由 AI 生成】', key: Key('companion-ai-label'), style: TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

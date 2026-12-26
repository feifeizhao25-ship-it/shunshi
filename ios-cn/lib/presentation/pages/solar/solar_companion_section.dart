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
import '../../../core/network/domestic_headers.dart';

/// 节气页上的七日小计划、完成项打卡和回看入口。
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
      withDomesticHeaders(Dio(BaseOptions(
        baseUrl: normalizeApiBaseUrl(AppConfig.apiBaseUrl),
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 15),
      )));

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

  List<Map<String, dynamic>> _todayActions() {
    final plan = _plan;
    if (plan == null) return const [];
    final days = (plan['days'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    if (days.isEmpty) return const [];
    final actions = (days.first['actions'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    if (actions != null && actions.isNotEmpty) return actions;
    return [
      {'key': 'rest', 'label': '作息', 'text': days.first['rest']},
      {'key': 'diet', 'label': '饮食', 'text': days.first['diet']},
      {'key': 'movement', 'label': '动作', 'text': days.first['movement']},
      {'key': 'mood', 'label': '心情', 'text': days.first['mood']},
    ];
  }

  Future<void> _openCheckinSheet() async {
    final selected = <String>{};
    final feeling = TextEditingController();
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
          child: StatefulBuilder(
            builder: (context, setSheet) {
              final actions = _todayActions();
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('今天具体做到了哪一件', key: const Key('companion-checkin-title'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary(context))),
                      const SizedBox(height: 6),
                      Text('可以勾选一件或多件。不勾选也可以先记下今天打过卡。', style: TextStyle(fontSize: 13, color: AppColors.textSecondary(context))),
                      const SizedBox(height: 8),
                      ...actions.map((action) {
                        final key = action['key']?.toString() ?? '';
                        return CheckboxListTile(
                          key: Key('companion-action-$key'),
                          value: selected.contains(key),
                          contentPadding: EdgeInsets.zero,
                          title: Text(action['label']?.toString() ?? ''),
                          subtitle: Text(action['text']?.toString() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                          onChanged: (value) {
                            setSheet(() {
                              if (value == true) {
                                selected.add(key);
                              } else {
                                selected.remove(key);
                              }
                            });
                          },
                        );
                      }),
                      TextField(
                        key: const Key('companion-feeling'),
                        controller: feeling,
                        maxLength: 80,
                        decoration: const InputDecoration(labelText: '可选：记下此刻的感受', hintText: '比如：晚饭后走了一圈'),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          key: const Key('companion-checkin-confirm'),
                          onPressed: () => Navigator.of(sheetContext).pop(true),
                          child: const Text('记下今天'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
    final note = feeling.text.trim();
    feeling.dispose();
    if (confirmed != true) return;
    await _submitCheckin(selected.toList(), note);
  }

  Future<void> _submitCheckin(List<String> items, String feeling) async {
    setState(() => _busy = true);
    try {
      await _dio.post(
        '/api/v1/solar-companion/checkin',
        data: {
          if (items.isNotEmpty) 'completed_items': items,
          if (feeling.isNotEmpty) 'feeling': feeling,
        },
        options: await _auth(),
      );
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
      today['recommend_reason'],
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

  Widget _statusBlock(Map<String, dynamic> review) {
    if (review['status_empty'] == true) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          review['status_empty_message']?.toString() ?? '这一段时间还没有睡眠、心情或精力记录。没有记录时不会补写示例分数，也不会画出示例曲线。',
          key: const Key('companion-status-empty'),
          style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary(context)),
        ),
      );
    }
    final status = review['status'] is Map ? Map<String, dynamic>.from(review['status'] as Map) : <String, dynamic>{};
    final comparison = status['comparison'] is Map ? Map<String, dynamic>.from(status['comparison'] as Map) : null;
    final items = (comparison?['items'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(status['need_more_message']?.toString() ?? '已经列出你记下的状态，样本还不够做前后对照。', key: const Key('companion-status-need-more'), style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary(context))),
      );
    }
    return Column(
      key: const Key('companion-status-compare'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        Text('本节气前后状态对照', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
        const SizedBox(height: 6),
        ...items.map((item) {
          final early = (item['early_average'] as num?)?.toDouble() ?? 0;
          final later = (item['later_average'] as num?)?.toDouble() ?? 0;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item['summary']?.toString() ?? '', style: TextStyle(fontSize: 12, height: 1.4, color: AppColors.textSecondary(context))),
              const SizedBox(height: 4),
              Row(children: [
                SizedBox(width: 36, child: Text('前', style: TextStyle(fontSize: 11, color: AppColors.textTertiary(context)))),
                Expanded(child: LinearProgressIndicator(value: (early / 5).clamp(0, 1), minHeight: 8, borderRadius: BorderRadius.circular(8))),
                const SizedBox(width: 8),
                Text(early.toStringAsFixed(1), style: const TextStyle(fontSize: 11)),
              ]),
              const SizedBox(height: 4),
              Row(children: [
                SizedBox(width: 36, child: Text('后', style: TextStyle(fontSize: 11, color: AppColors.textTertiary(context)))),
                Expanded(child: LinearProgressIndicator(value: (later / 5).clamp(0, 1), minHeight: 8, borderRadius: BorderRadius.circular(8))),
                const SizedBox(width: 8),
                Text(later.toStringAsFixed(1), style: const TextStyle(fontSize: 11)),
              ]),
            ]),
          );
        }),
      ],
    );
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
    final reasons = (plan['recommend_reasons'] as List?)?.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList() ?? [];
    final notes = (plan['audience_notes'] as List?)?.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList() ?? [];
    final highlights = (_review?['highlights'] as List?)?.map((e) => e.toString()).toList() ?? [];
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
            if ((today['recommend_reason'] ?? plan['recommend_reason']) != null) ...[
              const SizedBox(height: 8),
              Text('为什么这样安排', key: const Key('companion-reason-title'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
              const SizedBox(height: 4),
              Text((today['recommend_reason'] ?? plan['recommend_reason']).toString(), key: const Key('companion-reason'), style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.textSecondary(context))),
              ...reasons.skip(1).take(2).map((reason) => Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(reason, style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.textTertiary(context))),
                  )),
            ],
            ...notes.map((note) => Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(note, style: TextStyle(fontSize: 12, height: 1.4, color: AppColors.textTertiary(context))),
                )),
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
                onPressed: _busy || checked ? null : _openCheckinSheet,
                child: Text(checked ? '今日已打卡' : (plan['checkin_label']?.toString() ?? '记下今天做到的事')),
              ),
            ),
            if (_review != null) ...[
              const SizedBox(height: 16),
              Text(_review!['title']?.toString() ?? '这一节气我做到了什么', key: const Key('companion-review-title'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
              const SizedBox(height: 6),
              Text(_review!['summary']?.toString() ?? '', style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary(context))),
              ...highlights.map((line) => Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(line, style: TextStyle(fontSize: 12, color: AppColors.textSecondary(context))),
                  )),
              _statusBlock(_review!),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                OutlinedButton(key: const Key('companion-speak'), onPressed: () => _speak(), child: const Text('语音播报')),
                OutlinedButton(key: const Key('companion-share'), onPressed: _share, child: const Text('分享给家人')),
                TextButton(onPressed: () => context.push('/wellness-report'), child: const Text('查看回看卡')),
                TextButton(key: const Key('companion-annual'), onPressed: () => context.push('/solar-annual-review'), child: const Text('年度节气回顾')),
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

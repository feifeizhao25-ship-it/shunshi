import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/auth_copy.dart';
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
  String? _reviewError;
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
      String? reviewError;
      try {
        final reviewRes = await _dio.get('/api/v1/solar-companion/review', options: await _auth());
        if (reviewRes.data is Map && reviewRes.data['data'] is Map) {
          review = Map<String, dynamic>.from(reviewRes.data['data'] as Map);
        }
      } catch (error) {
        reviewError = friendlyApiError(error, fallback: '回看暂时加载不出来，请稍后重试。');
      }
      if (!mounted) return;
      setState(() {
        _plan = planRes.data is Map && planRes.data['data'] is Map
            ? Map<String, dynamic>.from(planRes.data['data'] as Map)
            : null;
        _review = review;
        _reviewError = review == null ? reviewError : null;
        _error = _plan == null ? '节气小计划暂时加载不出来，请稍后重试。' : null;
      });
      final snapshot = HomeWidgetSnapshot.fromPlan(
        plan: _plan,
        checkinDates: ((_plan?['checked_dates'] as List?) ?? const []).map((e) => e.toString()).toList(),
        today: _plan?['today']?.toString() ?? DateTime.now().toIso8601String().substring(0, 10),
        signedIn: review != null,
      );
      HomeWidgetBridge(client: _dio).publish(snapshot);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = friendlyApiError(error, fallback: '节气小计划暂时加载不出来，请稍后重试。'));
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
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyApiError(error, fallback: '打卡没有完成，请稍后重试'))));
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
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyApiError(error, fallback: '分享卡片暂时生成不了，请稍后重试'))));
      }
    }
  }

  Widget _softBlock(BuildContext context, {required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }

  List<Widget> _planItemCards(Map<String, dynamic> today) {
    final labeled = [
      {'key': 'rest', 'label': '作息', 'text': today['rest']},
      {'key': 'diet', 'label': '饮食', 'text': today['diet']},
      {'key': 'movement', 'label': '动作', 'text': today['movement']},
      {'key': 'mood', 'label': '心情', 'text': today['mood']},
    ];
    final hasLabeled = labeled.any((row) => (row['text']?.toString() ?? '').trim().isNotEmpty);
    final rows = hasLabeled ? labeled : _todayActions();
    return [
      for (var i = 0; i < rows.length; i++)
        if ((rows[i]['text']?.toString() ?? '').trim().isNotEmpty)
          Padding(
            padding: EdgeInsets.only(bottom: i == rows.length - 1 ? 0 : 11),
            child: _planItemCard(
              keyName: rows[i]['key']?.toString() ?? 'item-$i',
              label: rows[i]['label']?.toString() ?? '',
              text: _plainPlanText(rows[i]['text']?.toString() ?? '', rows[i]['label']?.toString() ?? ''),
            ),
          ),
    ];
  }

  String _plainPlanText(String raw, String label) {
    var text = raw.trim();
    final prefixes = [
      if (label.isNotEmpty) '$label：',
      if (label.isNotEmpty) '$label:',
      RegExp(r'^第\d+天' + (label.isEmpty ? '' : label) + r'[：:]'),
    ];
    for (final prefix in prefixes) {
      if (prefix is String && text.startsWith(prefix)) {
        text = text.substring(prefix.length).trim();
      } else if (prefix is RegExp) {
        text = text.replaceFirst(prefix, '').trim();
      }
    }
    return text.isEmpty ? raw.trim() : text;
  }

  Widget _planItemCard({required String keyName, required String label, required String text}) {
    final icon = switch (keyName) {
      'rest' => Icons.bedtime_outlined,
      'diet' => Icons.restaurant_outlined,
      'movement' => Icons.directions_walk_rounded,
      'mood' => Icons.sentiment_satisfied_alt_rounded,
      _ => Icons.spa_outlined,
    };
    return Container(
      key: Key('companion-plan-$keyName'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: AppColors.primary(context).withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(icon, size: 18, color: AppColors.primary(context)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (label.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.primary(context).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, height: 1.3, color: AppColors.primary(context))),
                  ),
                if (label.isNotEmpty) const SizedBox(height: 6),
                Text(text, style: TextStyle(fontSize: 14, height: 1.58, letterSpacing: 0.2, color: AppColors.textPrimary(context))),
              ],
            ),
          ),
        ],
      ),
    );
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
          final scale = item['key']?.toString() == 'sleep_hours' ? 12.0 : 5.0;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item['summary']?.toString() ?? '', style: TextStyle(fontSize: 12, height: 1.4, color: AppColors.textSecondary(context))),
              const SizedBox(height: 4),
              Row(children: [
                SizedBox(width: 36, child: Text('前', style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context)))),
                Expanded(child: LinearProgressIndicator(value: (early / scale).clamp(0, 1), minHeight: 8, borderRadius: BorderRadius.circular(8))),
                const SizedBox(width: 8),
                Text(early.toStringAsFixed(1), style: const TextStyle(fontSize: 12)),
              ]),
              const SizedBox(height: 4),
              Row(children: [
                SizedBox(width: 36, child: Text('后', style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context)))),
                Expanded(child: LinearProgressIndicator(value: (later / scale).clamp(0, 1), minHeight: 8, borderRadius: BorderRadius.circular(8))),
                const SizedBox(width: 8),
                Text(later.toStringAsFixed(1), style: const TextStyle(fontSize: 12)),
              ]),
            ]),
          );
        }),
      ],
    );
  }

  Widget _previousTermBlock(Map<String, dynamic> review) {
    if (review['previous_term_empty'] == true || review['previous_term'] == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          review['previous_term_empty_message']?.toString() ?? '上一节气还没有睡眠、心情或精力记录。没有上一节气的真实记录时，这里不展示示例对照。',
          key: const Key('companion-previous-empty'),
          style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary(context)),
        ),
      );
    }
    final previous = review['previous_term'] is Map ? Map<String, dynamic>.from(review['previous_term'] as Map) : <String, dynamic>{};
    final items = (previous['items'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(previous['need_more_message']?.toString() ?? review['previous_term_summary']?.toString() ?? '', key: const Key('companion-previous-need-more'), style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary(context))),
      );
    }
    return Column(
      key: const Key('companion-previous-compare'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        Text('与上一节气对照', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
        const SizedBox(height: 6),
        ...items.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(item['summary']?.toString() ?? '', style: TextStyle(fontSize: 12, height: 1.45, color: AppColors.textSecondary(context))),
            )),
      ],
    );
  }

  Widget _milestoneBlock(Map<String, dynamic> review) {
    final streak = review['streak_label']?.toString() ?? '';
    final milestones = (review['milestones'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        key: const Key('companion-milestones'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (streak.isNotEmpty) Text(streak, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
          if (review['milestones_empty'] == true)
            Text(review['milestones_empty_message']?.toString() ?? '还没有达到节律里程碑。', style: TextStyle(fontSize: 12, height: 1.45, color: AppColors.textSecondary(context)))
          else
            ...milestones.map((item) => Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(item['title']?.toString() ?? '', style: TextStyle(fontSize: 12, height: 1.45, color: AppColors.textSecondary(context))),
                )),
        ],
      ),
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
    final card = Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Container(
        key: const Key('solar-companion-card'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface(context),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('跟着节气过日子', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.4, color: AppColors.textPrimary(context))),
            const SizedBox(height: 8),
            Text(plan['positioning']?.toString() ?? '跟着节气过日子的自我管理陪伴', style: TextStyle(fontSize: 13, height: 1.55, letterSpacing: 0.2, color: AppColors.textSecondary(context))),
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
            if (today.isNotEmpty) ..._planItemCards(today),
            if ((today['recommend_reason'] ?? plan['recommend_reason']) != null) ...[
              const SizedBox(height: 12),
              _softBlock(
                context,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('为什么这样安排', key: const Key('companion-reason-title'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.45, color: AppColors.textPrimary(context))),
                    const SizedBox(height: 8),
                    Text((today['recommend_reason'] ?? plan['recommend_reason']).toString(), key: const Key('companion-reason'), style: TextStyle(fontSize: 13, height: 1.6, letterSpacing: 0.2, color: AppColors.textSecondary(context))),
                    ...reasons.skip(1).take(2).map((reason) => Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(reason, style: TextStyle(fontSize: 13, height: 1.6, letterSpacing: 0.2, color: AppColors.textTertiary(context))),
                        )),
                  ],
                ),
              ),
            ],
            ...notes.map((note) => Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(note, style: TextStyle(fontSize: 12, height: 1.55, letterSpacing: 0.2, color: AppColors.textTertiary(context))),
                )),
            const SizedBox(height: 10),
            ...days.skip(1).take(2).map((day) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('第${day['day']}天 · ${day['focus']}', style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.textTertiary(context))),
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
              _softBlock(
                context,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_review!['title']?.toString() ?? '这一节气我做到了什么', key: const Key('companion-review-title'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.45, color: AppColors.textPrimary(context))),
                    const SizedBox(height: 8),
                    Text(_review!['summary']?.toString() ?? '', style: TextStyle(fontSize: 13, height: 1.6, letterSpacing: 0.2, color: AppColors.textSecondary(context))),
                    ...highlights.map((line) => Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(line, style: TextStyle(fontSize: 13, height: 1.55, color: AppColors.textSecondary(context))),
                        )),
                    _statusBlock(_review!),
                    _previousTermBlock(_review!),
                    _milestoneBlock(_review!),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: OutlinedButton(key: const Key('companion-speak'), onPressed: () => _speak(), child: const Text('语音播报'))),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton(key: const Key('companion-share'), onPressed: _share, child: const Text('分享给家人'))),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: TextButton(onPressed: () => context.push('/wellness-report'), child: const Text('查看回看卡'))),
                const SizedBox(width: 8),
                Expanded(child: TextButton(key: const Key('companion-annual'), onPressed: () => context.push('/solar-annual-review'), child: const Text('年度节气回顾'))),
              ]),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(key: const Key('companion-archive'), onPressed: () => context.push('/solar-rhythm-archive'), child: const Text('个人节律档案')),
              ),
            ] else if (_reviewError != null) ...[
              const SizedBox(height: 12),
              Text(_reviewError!, key: const Key('companion-review-error'), style: TextStyle(fontSize: 13, color: AppColors.textSecondary(context))),
            ],
            const SizedBox(height: 8),
            Text(plan['disclaimer']?.toString() ?? '以上内容仅供日常生活参考，不构成医疗诊断。', style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.textTertiary(context))),
            if (plan['ai_generated'] == true)
              const Text('【本内容由 AI 生成】', key: Key('companion-ai-label'), style: TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight.isFinite) {
          return SingleChildScrollView(child: card);
        }
        return card;
      },
    );
  }
}

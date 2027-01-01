// ignore_for_file: unused_field, unused_import
/// 养生日记页 V3 — 接 API
library;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../../design_system/theme.dart';
import '../../../core/solar_term/solar_term_table.dart';
import '../../../core/config/app_config.dart';
import '../../../design_system/app_colors.dart';
import '../../../data/network/session.dart';
import '../../../data/network/journal_payload.dart';
import 'journal_score_row.dart';
import '../../widgets/status_bar_area.dart';

class DiaryPageV2 extends StatefulWidget {
  const DiaryPageV2({super.key});

  @override
  State<DiaryPageV2> createState() => _DiaryPageV2State();
}

class _DiaryPageV2State extends State<DiaryPageV2> {
  static final _baseUrl = normalizeApiBaseUrl(AppConfig.apiBaseUrl);
  final _dio = withSessionAuth(Dio(BaseOptions(baseUrl: _baseUrl, connectTimeout: const Duration(seconds: 8))));
  final _noteController = TextEditingController();
  
  String _selectedMood = '平和';
  // 后端要求精力、睡眠质量各是 1–5 分；和心情一样默认选中「3 一般」，用户可改。
  int _energy = 3;
  int _sleepQuality = 3;
  // 入睡/醒来时间由用户自己选择；没选就是空，不预填示例时间，也不会提交。
  String? _sleepTime;
  String? _wakeTime;
  bool _teaDone = false;
  bool _meditationDone = false;
  bool _exerciseDone = false;
  bool _saving = false;
  bool _loading = false;

  List<Map<String, dynamic>> _recentEntries = [];
  String _aiInsight = '';

  static const _moods = ['开心', '平和', '疲劳', '忧郁', '焦虑', '愤怒'];
  static const _moodIcons = {
    '开心': Icons.sentiment_satisfied,
    '平和': Icons.yard,
    '疲劳': Icons.bed,
    '忧郁': Icons.cloud,
    '焦虑': Icons.flash_on,
    '愤怒': Icons.local_fire_department,
  };

  @override
  void initState() {
    super.initState();
    _fetchEntries();
  }

  Future<void> _fetchEntries() async {
    final uid = currentUserId();
    if (uid == null) {
      // 没有登录令牌就没有「我的日记」可取；不再用 user-001 / guest 去撞别人的数据。
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final res = await _dio.get('/api/v1/journal/entries/${Uri.encodeComponent(uid)}', queryParameters: {'limit': 7});
      final entries = journalEntriesFromBody(res.data);
      if (entries != null) _recentEntries = entries;
      try {
        final insights = await _dio.get('/api/v1/journal/insights/${Uri.encodeComponent(uid)}');
        final text = journalInsightFromBody(insights.data);
        if (text != null) _aiInsight = text;
      } catch (_) {}
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _saveEntry() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _dio.post('/api/v1/journal/entry', data: journalEntryBody(
        moodLabel: _selectedMood,
        energy: _energy,
        sleepQuality: _sleepQuality,
        notes: _noteController.text,
        tags: [if (_teaDone) '喝茶', if (_meditationDone) '冥想', if (_exerciseDone) '运动'],
      ));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('日记已保存'), backgroundColor: AppColors.primary(context)),
        );
        _noteController.clear();
        _fetchEntries();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存失败，请重试'), backgroundColor: Colors.red.shade400),
        );
      }
    }
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final solarTerms = ['小寒','大寒','立春','雨水','惊蛰','春分','清明','谷雨','立夏','小满','芒种','夏至','小暑','大暑','立秋','处暑','白露','秋分','寒露','霜降','立冬','小雪','大雪','冬至'];
    final approxIdx = ((now.month - 1) * 2 + (now.day >= 6 ? 1 : 0)) % 24;
    // 节气查天文计算的节气表（与后端同一份数据）；超出表的年份才回退到近似
    final termName = currentSolarTermName() ?? solarTerms[approxIdx];
    
    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: RefreshIndicator(
        onRefresh: _fetchEntries,
        color: AppColors.primary(context),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            // Header
            SliverToBoxAdapter(
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Row(children: [
                    Text('养生日记', style: TextStyle(
                      fontFamily: ShunShiTypography.serifFamily,
                      fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.textPrimary(context),
                    )),
                    const Spacer(),
                    Text('${now.month}月${now.day}日 · $termName',
                      style: TextStyle(fontSize: 13, color: AppColors.textTertiary(context))),
                  ]),
                ),
              ),
            ),

            // Quote
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: Text('"顺应四时节气，静听身体韵律。"', style: TextStyle(
                  fontFamily: ShunShiTypography.serifFamily,
                  fontSize: 14, fontStyle: FontStyle.italic, color: AppColors.textTertiary(context),
                )),
              ),
            ),

            // 睡眠质量
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: AppColors.surface(context), borderRadius: BorderRadius.circular(16)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(Icons.bedtime, color: AppColors.primary(context), size: 20),
                      const SizedBox(width: 8),
                      Text('睡眠质量', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
                    ]),
                    const SizedBox(height: 16),
                    Row(children: [
                      Expanded(child: _buildTimeInput('入睡时间', _sleepTime, 22, 30, (v) => setState(() => _sleepTime = v))),
                      const SizedBox(width: 16),
                      Expanded(child: _buildTimeInput('醒来时间', _wakeTime, 7, 0, (v) => setState(() => _wakeTime = v))),
                    ]),
                    const SizedBox(height: 16),
                    JournalScoreRow(label: '睡眠质量', value: _sleepQuality, onChanged: (v) => setState(() => _sleepQuality = v), activeColor: AppColors.primary(context), textColor: AppColors.textPrimary(context), lowHint: '1 很差', highHint: '5 很好'),
                  ]),
                ),
              ),
            ),

            // 情绪图谱
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: AppColors.surface(context), borderRadius: BorderRadius.circular(16)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(Icons.self_improvement, color: AppColors.primary(context), size: 20),
                      const SizedBox(width: 8),
                      Text('情绪图谱', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
                    ]),
                    const SizedBox(height: 14),
                    Wrap(spacing: 8, runSpacing: 8, children: _moods.map((m) => GestureDetector(
                      onTap: () => setState(() => _selectedMood = m),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: _selectedMood == m ? AppColors.primary(context).withOpacity(0.1) : AppColors.surfaceContainerLow(context),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _selectedMood == m ? AppColors.primary(context) : Colors.transparent),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(_moodIcons[m] ?? Icons.sentiment_neutral, size: 16, color: _selectedMood == m ? AppColors.primary(context) : AppColors.textTertiary(context)),
                          const SizedBox(width: 4),
                          Text(m, style: TextStyle(fontSize: 13, color: _selectedMood == m ? AppColors.primary(context) : AppColors.textTertiary(context), fontWeight: FontWeight.w500)),
                        ]),
                      ),
                    )).toList()),
                    const SizedBox(height: 16),
                    JournalScoreRow(label: '精力', value: _energy, onChanged: (v) => setState(() => _energy = v), activeColor: AppColors.primary(context), textColor: AppColors.textPrimary(context), lowHint: '1 疲惫', highHint: '5 充沛'),
                  ]),
                ),
              ),
            ),

            // 每日仪式
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: AppColors.surface(context), borderRadius: BorderRadius.circular(16)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(Icons.done_all, color: AppColors.primary(context), size: 20),
                      const SizedBox(width: 8),
                      Text('每日仪式', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
                    ]),
                    const SizedBox(height: 14),
                    _buildRitualCheck(Icons.emoji_food_beverage, '饮茶', _teaDone, (v) => setState(() => _teaDone = v)),
                    _buildRitualCheck(Icons.air, '冥想', _meditationDone, (v) => setState(() => _meditationDone = v)),
                    _buildRitualCheck(Icons.directions_walk, '运动', _exerciseDone, (v) => setState(() => _exerciseDone = v)),
                  ]),
                ),
              ),
            ),

            // 备注
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: AppColors.surface(context), borderRadius: BorderRadius.circular(14)),
                  child: TextField(
                    controller: _noteController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: '今天的身体感受、心情记录...',
                      hintStyle: TextStyle(color: AppColors.textTertiary(context), fontSize: 14),
                      border: InputBorder.none,
                    ),
                    style: TextStyle(fontSize: 14, color: AppColors.textPrimary(context)),
                  ),
                ),
              ),
            ),

            // 保存按钮
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                child: SizedBox(
                  width: double.infinity, height: 48,
                  child: ElevatedButton(
                    onPressed: _saving ? null : _saveEntry,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary(context),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _saving
                      ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : Text('保存日记', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)),
                  ),
                ),
              ),
            ),

            // AI洞察
            if (_aiInsight.isNotEmpty) SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF144227), Color(0xFF2D7A4A)]),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(Icons.smart_toy, color: Color(0xFFE4C285), size: 18),
                      const SizedBox(width: 8),
                      Text('AI 洞察', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)),
                    ]),
                    const SizedBox(height: 10),
                    Text(_aiInsight, style: TextStyle(fontSize: 13, color: Colors.white70, height: 1.6)),
                  ]),
                ),
              ),
            ),

            // 历史记录
            if (_recentEntries.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                  child: Text('最近记录', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
                ),
              ),
              SliverList(
                delegate: SliverChildBuilderDelegate((ctx, i) {
                  final e = _recentEntries[i];
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: AppColors.surface(context), borderRadius: BorderRadius.circular(12)),
                      child: Row(children: [
                        Icon(_moodIcons[moodLabelOfEntry(e, zh: true)] ?? Icons.sentiment_neutral, color: AppColors.primary(context), size: 20),
                        const SizedBox(width: 10),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(moodLabelOfEntry(e, zh: true) ?? '', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textPrimary(context))),
                          Text(journalEntryDateLabel(e), style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
                        ])),
                        if (journalEntryHasNotes(e)) Icon(Icons.notes, color: AppColors.textTertiary(context), size: 16),
                      ]),
                    ),
                  );
                }, childCount: _recentEntries.length),
              ),
            ],

            SliverPadding(padding: EdgeInsets.only(bottom: pageScrollBottomClearance(context))),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeInput(String label, String? value, int defaultHour, int defaultMinute, ValueChanged<String> onChanged) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.surfaceContainerLow(context), borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
        const SizedBox(height: 4),
        GestureDetector(
          onTap: () async {
            final parts = (value ?? '').split(':');
            final time = await showTimePicker(context: context,
              initialTime: parts.length == 2
                  ? TimeOfDay(hour: int.tryParse(parts[0]) ?? defaultHour, minute: int.tryParse(parts[1]) ?? defaultMinute)
                  : TimeOfDay(hour: defaultHour, minute: defaultMinute));
            if (time != null) onChanged('${time.hour.toString().padLeft(2,'0')}:${time.minute.toString().padLeft(2,'0')}');
          },
          child: Text(value ?? '点击选择', style: TextStyle(
            fontSize: value == null ? 16 : 24,
            fontWeight: value == null ? FontWeight.w400 : FontWeight.bold,
            color: value == null ? AppColors.textTertiary(context) : AppColors.textPrimary(context),
          )),
        ),
      ]),
    );
  }

  Widget _buildRitualCheck(IconData icon, String label, bool done, ValueChanged<bool> onToggle) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: GestureDetector(
        onTap: () => onToggle(!done),
        child: Row(children: [
          Icon(icon, color: AppColors.primary(context), size: 18),
          const SizedBox(width: 10),
          Text(label, style: TextStyle(fontSize: 14, color: AppColors.textPrimary(context))),
          const Spacer(),
          Container(
            width: 22, height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? AppColors.primary(context) : Colors.transparent,
              border: Border.all(color: done ? AppColors.primary(context) : AppColors.borderGhost(context)),
            ),
            child: done ? Icon(Icons.check, size: 14, color: Colors.white) : null,
          ),
        ]),
      ),
    );
  }
}

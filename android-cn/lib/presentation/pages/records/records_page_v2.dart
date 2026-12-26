/// 养生记录页 V3 — 接 API
/// GET /api/v1/records/care/today, /care/stats, /emotion, /sleep
library;

import 'package:dio/dio.dart';
import '../../../core/config/app_config.dart';
import '../../widgets/state_view.dart';
import '../../widgets/illustrated_widgets.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../design_system/theme.dart';
import '../../../data/network/session.dart';
import '../../widgets/cn_back_button.dart';
import '../../../core/network/domestic_headers.dart';

class RecordsPageV2 extends StatefulWidget {
  const RecordsPageV2({super.key});
  @override
  State<RecordsPageV2> createState() => _RecordsPageV2State();
}

class _RecordsPageV2State extends State<RecordsPageV2> {
  static final String _baseUrl = normalizeApiBaseUrl(AppConfig.apiBaseUrl);
  final _dio = withDomesticHeaders(Dio(BaseOptions(baseUrl: _baseUrl, connectTimeout: const Duration(seconds: 8))));
  
  int _weekStreak = 0;
  int _totalPoints = 0;
  int _todayDone = 0;
  int _todayTotal = 3;
  List<Map<String, dynamic>> _emotionTrends = [];
  Map<String, dynamic> _sleepStats = {};
  bool _loading = true;
  String? _token;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _getToken();
    await _fetchData();
  }

  Future<void> _getToken() async {
    // 用本机已有的登录令牌；没有才建一个游客会话并保存（不再每次打开页面都换一个空账号）。
    _token = await ensureSessionToken(_dio);
  }

  Future<void> _fetchData() async {
    if (_token == null) { setState(() => _loading = false); return; }
    final headers = {'Authorization': 'Bearer $_token'};
    try {
      final results = await Future.wait([
        _dio.get('/api/v1/records/care/stats', options: Options(headers: headers)),
        _dio.get('/api/v1/records/care/today', options: Options(headers: headers)),
        _dio.get('/api/v1/records/emotion/trends', options: Options(headers: headers)),
        _dio.get('/api/v1/records/sleep/stats', options: Options(headers: headers)),
      ]);
      // Stats
      final stats = results[0].data;
      if (stats is Map && stats['data'] is Map) {
        final d = stats['data'] as Map<String, dynamic>;
        _weekStreak = d['week_streak'] as int? ?? 0;
        _totalPoints = d['total_points'] as int? ?? 0;
      }
      // Today
      final today = results[1].data;
      if (today is Map && today['data'] is Map) {
        final d = today['data'] as Map<String, dynamic>;
        _todayDone = d['completed'] as int? ?? 0;
        _todayTotal = d['total'] as int? ?? 3;
      }
      // Emotion trends
      final emotions = results[2].data;
      // 后端：{data: {trends: [{date, avg_mood(1–5), count}], ...}}；旧版直接是列表，两种都认。
      final eData = emotions is Map ? emotions['data'] : null;
      final eList = eData is List ? eData : (eData is Map && eData['trends'] is List ? eData['trends'] as List : const []);
      _emotionTrends = eList.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      // Sleep stats
      final sleep = results[3].data;
      if (sleep is Map && sleep['data'] is Map) {
        _sleepStats = Map<String, dynamic>.from(sleep['data'] as Map);
      }
    } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? ShunShiColors.darkBackground : ShunShiColors.background;

    if (_loading) return Scaffold(backgroundColor: bg, body: const LoadingSkeleton());

    final progress = _todayTotal > 0 ? _todayDone / _todayTotal : 0.0;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        leading: CnBackButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.pop()),
        title: Text('养生记录', style: TextStyle(fontFamily: ShunShiTypography.serifFamily, fontSize: 18, fontWeight: FontWeight.w600)),
      ),
      body: RefreshIndicator(
        color: ShunShiColors.primary,
        onRefresh: _fetchData,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const PageHeroBanner(
              asset: 'assets/images/wellness/ss_hero_records.webp',
              title: '日日有记，心中有数',
              subtitle: '习惯、睡眠与心情，都在这里',
              height: 140,
            ),
            const SizedBox(height: 14),
            // Stats card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF144227), Color(0xFF2D7A4A)]),
                borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Expanded(child: _buildStat('本周打卡', '$_weekStreak天')),
                Expanded(child: _buildStat('今日完成', '$_todayDone/$_todayTotal')),
                Expanded(child: _buildStat('累计积分', '$_totalPoints')),
              ]),
            ),
            const SizedBox(height: 16),

            // Today progress
            Text('今日进度', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: ShunShiColors.textPrimary)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: ShunShiColors.surface, borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(progress >= 1.0 ? Icons.celebration : Icons.wb_sunny, color: ShunShiColors.primary, size: 18),
                  const SizedBox(width: 8),
                  Text('今天', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ShunShiColors.textPrimary)),
                  const Spacer(),
                  Text('${(progress * 100).toInt()}%', style: TextStyle(fontSize: 14, color: ShunShiColors.primary, fontWeight: FontWeight.w500)),
                ]),
                const SizedBox(height: 8),
                Text(progress >= 1.0 ? '已完成全部习惯！' : '已完成 $_todayDone/$_todayTotal 项习惯',
                  style: TextStyle(fontSize: 14, color: ShunShiColors.textSecondary)),
                const SizedBox(height: 8),
                ClipRRect(borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(value: progress, backgroundColor: ShunShiColors.surfaceContainerLow, color: ShunShiColors.primary, minHeight: 4)),
              ]),
            ),
            const SizedBox(height: 16),
            ListTile(
              key: const Key('records-constitution-timeline'),
              contentPadding: EdgeInsets.zero,
              title: const Text('体质变化时间线'),
              subtitle: const Text('查看你保存过的自测记录。没有历史时不会展示示例结果。'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/constitution-timeline'),
            ),
            ListTile(
              key: const Key('records-annual-review'),
              contentPadding: EdgeInsets.zero,
              title: const Text('年度节气回顾'),
              subtitle: const Text('汇总你走过的节气、完成的小事和真实状态记录。没有记录时不会补写示例。'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/solar-annual-review'),
            ),
            const SizedBox(height: 16),

            if (_sleepStats['avg_hours'] == null && _sleepStats['avg_quality'] == null && _emotionTrends.isEmpty) ...[
              const IllustratedEmptyState(
                title: '还没有睡眠与心情记录',
                message: '写一篇养生日记或记录睡眠后，这里会出现你的变化趋势。',
                asset: 'assets/images/wellness/ss_empty_records.webp',
              ),
              const SizedBox(height: 16),
            ],
            // Sleep stats
            if (_sleepStats['avg_hours'] != null || _sleepStats['avg_quality'] != null) ...[
              Text('睡眠统计', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: ShunShiColors.textPrimary)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: ShunShiColors.surface, borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  Icon(Icons.bedtime, color: ShunShiColors.primary, size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('平均睡眠', style: TextStyle(fontSize: 14, color: ShunShiColors.textTertiary)),
                    Text(_sleepStats['avg_hours'] == null ? '-' : '${_sleepStats['avg_hours']}小时', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: ShunShiColors.textPrimary)),
                  ])),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('质量评分', style: TextStyle(fontSize: 14, color: ShunShiColors.textTertiary)),
                    Text(_sleepStats['avg_quality'] == null ? '-' : '${_sleepStats['avg_quality']}/5', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: ShunShiColors.textPrimary)),
                  ])),
                ]),
              ),
              const SizedBox(height: 16),
            ],

            // Emotion trends
            if (_emotionTrends.isNotEmpty) ...[
              Text('情绪趋势', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: ShunShiColors.textPrimary)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: ShunShiColors.surface, borderRadius: BorderRadius.circular(14)),
                child: MiniBarChart(
                  values: _emotionTrends.take(7).map((e) => ((e['avg_mood'] as num?) ?? 3).toDouble()).toList(),
                  labels: _emotionTrends.take(7).map((e) => e['date']?.toString().substring(5, 10) ?? '').toList(),
                ),
              ),
              ..._emotionTrends.take(5).map((e) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GestureDetector(
                  onTap: () => context.push('/wellness-diary'),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: ShunShiColors.surface, borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      Icon(_emotionIcon((e['avg_mood'] as num?)?.round() ?? 3), color: ShunShiColors.primary, size: 18),
                      const SizedBox(width: 10),
                      Text(e['date']?.toString().substring(5, 10) ?? '', style: TextStyle(fontSize: 14, color: ShunShiColors.textSecondary)),
                      const Spacer(),
                      Text(_emotionLabel((e['avg_mood'] as num?)?.round() ?? 3), style: TextStyle(fontSize: 14, color: ShunShiColors.textPrimary)),
                      const SizedBox(width: 6),
                      Icon(Icons.chevron_right, size: 16, color: ShunShiColors.textTertiary),
                    ]),
                  ),
                ),
              )),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStat(String label, String value) {
    return Column(children: [
      Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
      Text(label, style: TextStyle(fontSize: 13, color: Colors.white70)),
    ]);
  }

  IconData _emotionIcon(int mood) {
    if (mood >= 4) return Icons.sentiment_satisfied;
    if (mood >= 3) return Icons.sentiment_neutral;
    return Icons.sentiment_dissatisfied;
  }

  String _emotionLabel(int mood) {
    if (mood >= 5) return '很开心';
    if (mood >= 4) return '心情不错';
    if (mood >= 3) return '比较平静';
    if (mood >= 2) return '有些疲惫';
    return '心情低落';
  }
}

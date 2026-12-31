// ignore_for_file: unused_field
/// 成就勋章页 — 参考UI _6
/// 从 SharedPreferences 读取用户数据生成成就进度
library;

import 'package:flutter/material.dart';
import '../../widgets/illustrated_widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import '../../../core/config/app_config.dart';
import '../../../data/network/progress_api.dart';
import '../../../data/network/session.dart';
import '../../../design_system/theme.dart';
import '../../widgets/cn_back_button.dart';
import '../../../core/network/domestic_headers.dart';

class AchievementPageV2 extends StatefulWidget {
  const AchievementPageV2({super.key});

  @override
  State<AchievementPageV2> createState() => _AchievementPageV2State();
}

class _AchievementPageV2State extends State<AchievementPageV2> {
  int _chatCount = 0;
  int _diaryCount = 0;
  int _favoriteCount = 0;
  int _checkinStreak = 0;
  int _points = 0;
  UserProgress? _progress;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  /// 数字全部来自服务端（打卡 / 日记 / 收藏 / 聊天写入接口留下的记录），不再读本地从来没人写过的计数，
  /// 也不再用「聊天×10 + 日记×20…」自己拼一个积分（复测 B03：成就页永远 0）。
  Future<void> _loadStats() async {
    final dio = withDomesticHeaders(Dio(BaseOptions(baseUrl: normalizeApiBaseUrl(AppConfig.apiBaseUrl), connectTimeout: const Duration(seconds: 8))));
    final token = await ensureSessionToken(dio);
    final p = token == null ? null : await fetchUserProgress(dio, token: token);
    if (!mounted) return;
    setState(() {
      _progress = p;
      _loaded = true;
      _chatCount = p?.chatCount ?? 0;
      _diaryCount = p?.journalCount ?? 0;
      _favoriteCount = p?.favoriteCount ?? 0;
      _checkinStreak = p?.streakDays ?? 0;
      _points = p?.points ?? 0;
    });
  }

  int get _level => _progress?.level ?? 1;
  String get _levelTitle => (_progress?.levelName.isNotEmpty ?? false) ? _progress!.levelName : '初学者';
  String get _nextLevelTitle => _progress?.nextLevelName ?? '已满级';
  int get _nextLevelPoints => _progress?.nextLevelPoints ?? 0;

  List<_Badge> get _badges => [
    _Badge(Icons.wb_sunny, '早起达人', '已记下 $_checkinStreak/10 天', _checkinStreak >= 10, _checkinStreak / 10, ShunShiColors.primary),
    _Badge(Icons.eco, '节气使者', '顺时而养', _checkinStreak >= 3, _checkinStreak / 3, const Color(0xFF2D7A4A)),
    _Badge(Icons.storm, '养生先锋', '聊天$_chatCount/50次', _chatCount >= 50, _chatCount / 50, const Color(0xFF74593C)),
    _Badge(Icons.auto_stories, '日记达人', '日记$_diaryCount/30篇', _diaryCount >= 30, _diaryCount / 30, const Color(0xFF7c5cfc)),
    _Badge(Icons.favorite, '收藏家', '收藏$_favoriteCount/10个', _favoriteCount >= 10, _favoriteCount / 10, Colors.pink),
    _Badge(Icons.history_edu, '百日功成', '打卡$_checkinStreak/100天', _checkinStreak >= 100, _checkinStreak / 100, Colors.orange),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? ShunShiColors.darkBackground : ShunShiColors.background;
    final badges = _badges;
    final unlocked = badges.where((b) => b.unlocked).toList();
    final locked = badges.where((b) => !b.unlocked).toList();
    final progress = _nextLevelPoints > 0 ? _points / _nextLevelPoints : 1.0;
    final remaining = _nextLevelPoints - _points;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        leading: CnBackButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.pop()),
        title: Text('成就勋章', style: TextStyle(fontFamily: ShunShiTypography.serifFamily, fontSize: 18, fontWeight: FontWeight.w600)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            const PageHeroBanner(
              asset: 'assets/images/wellness/ss_hero_achievement.webp',
              title: '登高有径，日积月累',
              subtitle: '记录您的每一次健康修行',
              height: 140,
            ),
            const SizedBox(height: 16),

            if (_loaded && _progress == null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: ShunShiColors.primary.withOpacity(0.06), borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  const Expanded(child: Text('暂时读不到你的成就数据，请检查网络后重试。', style: TextStyle(fontSize: 13))),
                  TextButton(onPressed: () { setState(() => _loaded = false); _loadStats(); }, child: const Text('重试')),
                ]),
              ),
              const SizedBox(height: 12),
            ],
            // Points & Level Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF144227), Color(0xFF2D7A4A)]),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  Text('$_points', style: TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: Colors.white)),
                  Text('积分', style: TextStyle(fontSize: 14, color: Colors.white70)),
                  const SizedBox(height: 8),
                  Text('当前等级：$_levelTitle', style: TextStyle(fontSize: 14, color: Color(0xFFE4C285))),
                  if (_level < 5) ...[
                    const SizedBox(height: 4),
                    Text('下一级：$_nextLevelTitle', style: TextStyle(fontSize: 13, color: Colors.white70)),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress.clamp(0.0, 1.0),
                        backgroundColor: Colors.white24,
                        color: Color(0xFFE4C285), minHeight: 6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('距离升级还需 $remaining 积分', style: TextStyle(fontSize: 13, color: Colors.white70)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Stats row
            Row(children: [
              _statCard('聊天', _chatCount, Icons.chat),
              const SizedBox(width: 8),
              _statCard('日记', _diaryCount, Icons.auto_stories),
              const SizedBox(width: 8),
              _statCard('收藏', _favoriteCount, Icons.favorite_border),
              const SizedBox(width: 8),
              _statCard('连续', _checkinStreak, Icons.local_fire_department),
            ]),
            const SizedBox(height: 20),

            // Unlocked badges
            Row(children: [
              Text('已获荣光', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w300, fontFamily: ShunShiTypography.serifFamily, color: ShunShiColors.textPrimary)),
              const Spacer(),
              Text('${unlocked.length} / ${badges.length} 已解锁', style: TextStyle(fontSize: 13, color: ShunShiColors.textTertiary)),
            ]),
            const SizedBox(height: 12),

            if (unlocked.isNotEmpty) GridView.count(
              crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.9 / (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 2.5),
              children: unlocked.map((b) => _buildBadgeCard(b)).toList(),
            ),

            if (locked.isNotEmpty) ...[
              const SizedBox(height: 24),
              Row(children: [
                Text('待登峰造极', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w300, fontFamily: ShunShiTypography.serifFamily, color: ShunShiColors.textPrimary)),
              ]),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.9 / (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 2.5),
                children: locked.map((b) => _buildBadgeCard(b)).toList(),
              ),
            ],
            const SizedBox(height: 20),

            // AI tip
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: ShunShiColors.primary.withOpacity(0.06),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: ShunShiColors.primary.withOpacity(0.15)),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.auto_awesome, color: ShunShiColors.primary, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(_getAITip(), style: TextStyle(fontSize: 14, color: ShunShiColors.textSecondary, height: 1.5))),
              ]),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  String _getAITip() {
    if (_checkinStreak >= 7) return '本节气你做了$_checkinStreak件小事';
    if (_chatCount < 10) return '再和暖时禾AI聊${10 - _chatCount}次，即可解锁更多养生建议。';
    return '已记下 $_checkinStreak 天';
  }

  Widget _statCard(String label, int value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: ShunShiColors.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(children: [
          Icon(icon, size: 20, color: ShunShiColors.primary),
          const SizedBox(height: 4),
          Text('$value', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: ShunShiColors.textPrimary)),
          Text(label, style: TextStyle(fontSize: 12.5, color: ShunShiColors.textTertiary)),
        ]),
      ),
    );
  }

  static String _badgeAsset(String title) {
    const m = {
      '早起达人': 'ss_badge_early', '节气使者': 'ss_badge_term', '养生先锋': 'ss_badge_pine',
      '日记达人': 'ss_badge_diary', '冥想行者': 'ss_badge_meditate', '收藏家': 'ss_badge_collect',
      '百日功成': 'ss_badge_hundred', '全家康泰': 'ss_badge_family',
    };
    return 'assets/images/wellness/${m[title] ?? 'ss_badge_lotus'}.webp';
  }

  Widget _buildBadgeCard(_Badge badge) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: badge.unlocked ? ShunShiColors.surface : ShunShiColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: badge.unlocked && badge.color != null ? Border.all(color: badge.color!.withOpacity(0.3)) : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          BadgeImage(asset: _badgeAsset(badge.title), unlocked: badge.unlocked, size: 72),
          const SizedBox(height: 8),
          Text(badge.title, style: TextStyle(
            fontSize: 14, fontWeight: FontWeight.w600,
            color: badge.unlocked ? ShunShiColors.textPrimary : ShunShiColors.textTertiary,
          )),
          const SizedBox(height: 2),
          Text(badge.desc, style: TextStyle(fontSize: 12.5, color: ShunShiColors.textTertiary)),
          if (!badge.unlocked && badge.progress > 0) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: badge.progress.clamp(0.0, 1.0),
                minHeight: 3,
                backgroundColor: ShunShiColors.surfaceContainerLow,
                valueColor: AlwaysStoppedAnimation<Color>(badge.color ?? ShunShiColors.primary),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Badge {
  final IconData icon;
  final String title;
  final String desc;
  final bool unlocked;
  final double progress;
  final Color? color;
  const _Badge(this.icon, this.title, this.desc, this.unlocked, this.progress, this.color);
}

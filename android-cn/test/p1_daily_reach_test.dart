import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/core/router/widget_deep_link.dart';
import 'package:shunshi/data/models/home_widget_snapshot.dart';
import 'package:shunshi/data/models/share_poster_payload.dart';
import 'package:shunshi/data/services/today_plan_reminder.dart';
import 'package:shunshi/presentation/widgets/share_poster_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('小组件快照在无记录时使用真实引导文案', () {
    final snapshot = HomeWidgetSnapshot.fromPlan(
      plan: {
        'term': '冬至',
        'today': '2026-12-23',
        'today_checked': false,
        'checked_dates': <String>[],
        'window': {'next_name': '小寒', 'days_remaining': 8},
        'days': [
          {'focus': '把作息稳住', 'checkin_prompt': '今天这四件小事，做到一件就可以打卡。'},
        ],
      },
      checkinDates: const [],
      today: '2026-12-23',
      signedIn: true,
    );
    expect(snapshot.solarTerm, '冬至');
    expect(snapshot.todayOneThing, '把作息稳住');
    expect(snapshot.streakDays, 0);
    expect(snapshot.emptyHint, HomeWidgetSnapshot.emptyStreak);
    expect(snapshot.toBridgeMap()['today_one_thing'], '把作息稳住');
  });

  test('未登录小组件不编造连续天数', () {
    final snapshot = HomeWidgetSnapshot.fromPlan(
      plan: {'term': '冬至'},
      checkinDates: const ['2026-12-23'],
      today: '2026-12-23',
      signedIn: false,
    );
    expect(snapshot.streakDays, 0);
    expect(snapshot.todayOneThing, HomeWidgetSnapshot.emptyToday);
    expect(snapshot.emptyHint.contains('示例'), isTrue);
  });

  test('连续记录天数只统计真实打卡日期', () {
    expect(HomeWidgetSnapshot.consecutiveStreak(['2026-12-23', '2026-12-22'], '2026-12-23'), 2);
    expect(HomeWidgetSnapshot.consecutiveStreak(['2026-12-20'], '2026-12-23'), 0);
  });

  test('回看海报默认脱敏且不含健康明细', () {
    final payload = SharePosterPayload.fromReview(review: {
      'term': '冬至',
      'empty': false,
      'checkin_count': 2,
      'share_title': '冬至回看卡',
      'share_text': '分享给家人',
      'disclaimer': '以上内容仅供日常生活参考，不构成医疗诊断。',
      'sleep_hours': 7.5,
      'mood': '焦虑',
    });
    expect(payload.desensitized, isTrue);
    expect(payload.brand, '暖时禾');
    expect(payload.summary.contains('2'), isTrue);
    final blob = '${payload.summary}${payload.lines}${payload.shareText}';
    expect(blob.contains('7.5'), isFalse);
    expect(blob.contains('焦虑'), isFalse);
  });

  test('家庭关怀海报去掉姓名和禁忌备注', () {
    final payload = SharePosterPayload.fromFamilyCare({
      'term': '冬至',
      'member_name': '张三',
      'relation': '母亲',
      'diet': '饮食：晚饭清淡',
      'taboo': '禁忌：不吃香菜',
      'disclaimer': '以上内容仅供日常生活参考，不构成医疗诊断。',
    });
    final blob = '${payload.title}${payload.subtitle}${payload.summary}${payload.lines}${payload.shareText}';
    expect(blob.contains('张三'), isFalse);
    expect(blob.contains('晚饭清淡'), isFalse);
    expect(blob.contains('不吃香菜'), isFalse);
    expect(payload.subtitle.contains('母亲'), isTrue);
  });

  test('今日小计划提醒避开夜间免打扰', () {
    expect(TodayPlanReminder.clampQuietHours(const TimeOfDay(hour: 23, minute: 10)).hour, 21);
    expect(TodayPlanReminder.clampQuietHours(const TimeOfDay(hour: 6, minute: 0)).hour, 7);
    expect(TodayPlanReminder.clampQuietHours(const TimeOfDay(hour: 8, minute: 0)).hour, 8);
  });

  test('小组件深链只接受已注册路径', () {
    expect(WidgetDeepLink.sanitize('shunshi://open/solar'), '/solar');
    expect(WidgetDeepLink.sanitize('/solar'), '/solar');
    expect(WidgetDeepLink.sanitize('/unknown'), isNull);
  });

  testWidgets('海报卡片展示暖时禾标识和合规声明', (tester) async {
    final payload = SharePosterPayload.fromReview(review: {
      'term': '冬至',
      'empty': true,
      'checkin_count': 0,
      'disclaimer': '以上内容仅供日常生活参考，不构成医疗诊断。',
    });
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SharePosterCard(payload: payload))));
    expect(find.byKey(const Key('share-poster-card')), findsOneWidget);
    expect(find.text('暖时禾'), findsWidgets);
    expect(find.textContaining('不构成医疗诊断'), findsOneWidget);
    expect(find.textContaining('不会补写示例'), findsOneWidget);
  });

  test('Android 小组件原生配置完整', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest.contains('ShunshiHomeWidgetProvider'), isTrue);
    expect(manifest.contains('POST_NOTIFICATIONS'), isTrue);
    expect(File('android/app/src/main/res/layout/shunshi_home_widget.xml').existsSync(), isTrue);
    expect(File('android/app/src/main/kotlin/com/shunshi/app/ShunshiHomeWidgetProvider.kt').existsSync(), isTrue);
  });

  test('国内双端关键路由对齐', () {
    final android = File('lib/core/router/app_router.dart').readAsStringSync();
    final ios = File('../ios-cn/lib/core/router/app_router.dart').readAsStringSync();
    final androidPaths = RegExp(r"path: '([^']+)'").allMatches(android).map((m) => m.group(1)!).toSet();
    final iosPaths = RegExp(r"path: '([^']+)'").allMatches(ios).map((m) => m.group(1)!).toSet();
    for (final path in ['/solar', '/today', '/family', '/wellness-report', '/skills', '/audio-player', '/solar-ai/:name', '/wellness-diary', '/achievements', '/constitution-result']) {
      expect(androidPaths.contains(path), isTrue, reason: 'android missing $path');
      expect(iosPaths.contains(path), isTrue, reason: 'ios missing $path');
    }
  });
}

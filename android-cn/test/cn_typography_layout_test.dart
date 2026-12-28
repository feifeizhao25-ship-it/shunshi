import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/design_system/cn_text_scale.dart';
import 'package:shunshi/presentation/pages/solar/solar_companion_section.dart';
import 'package:shunshi/presentation/widgets/cn_readable.dart';
import 'package:shunshi/presentation/widgets/personal_home_section.dart';
import 'package:shunshi/presentation/widgets/personal_home_strings_zh.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.handler);
  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  test('系统大字号会被钳在 0.9 到 1.15 之间', () {
    expect(CnTextScale.clamp(const TextScaler.linear(1.8)).scale(1), closeTo(1.15, 0.001));
    expect(CnTextScale.clamp(const TextScaler.linear(0.7)).scale(1), closeTo(0.9, 0.001));
    expect(CnTextScale.clamp(const TextScaler.linear(1.0)).scale(1), closeTo(1.0, 0.001));
  });

  test('空步骤不会被当成有内容', () {
    expect(CnReadable.hasText(null), isFalse);
    expect(CnReadable.hasText(''), isFalse);
    expect(CnReadable.hasText(const []), isFalse);
    expect(CnReadable.hasText(const ['按揉三次']), isTrue);
  });

  testWidgets('首页推荐卡把标题、理由和操作分层，大字号也不截断问候', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 780);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.6)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: PersonalHomeSection(
              strings: kPersonalHomeStringsZh,
              api: PersonalHomeApi(
                load: () async => {
                  'greeting': '今天先做一件 1 分钟的小事就好，比如三次深呼吸',
                  'personalization': {'enabled': true},
                  'suggestions': [
                    {
                      'id': 'term',
                      'category': 'seasonal',
                      'title': '冬至：白天最短，早睡晚起，适量活动',
                      'reason': '现在是冬至节气',
                      'duration_min': 5,
                    },
                  ],
                },
                setEnabled: (_) async {},
                complete: (_) async {},
                dismiss: (_) async {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('今天先做一件 1 分钟的小事就好，比如三次深呼吸'), findsOneWidget);
    expect(find.text('冬至：白天最短，早睡晚起，适量活动'), findsOneWidget);
    expect(find.text('为什么推荐给你'), findsOneWidget);
    expect(find.text('现在是冬至节气'), findsOneWidget);
    expect(find.text('做完了'), findsOneWidget);
    expect(find.text('不再推荐'), findsOneWidget);

    final greeting = tester.widget<Text>(find.byKey(const Key('personal-home-greeting')));
    expect(greeting.maxLines, isNull);
    expect(greeting.overflow, isNull);

    final title = tester.widget<Text>(find.text('冬至：白天最短，早睡晚起，适量活动'));
    expect(title.maxLines, isNull);
    expect(title.style?.height, 1.45);
  });

  testWidgets('节气七日计划按作息饮食动作心情分段展示', (tester) async {
    final dio = Dio()
      ..httpClientAdapter = _Adapter((options) async {
        if (options.path.contains('/solar-companion/plan')) {
          return ResponseBody.fromString(
            '{"success":true,"data":{"term":"冬至","positioning":"跟着节气过日子的自我管理陪伴","disclaimer":"以上内容仅供日常生活参考，不构成医疗诊断。","ai_generated":false,"today_checked":false,"recommend_reason":"现在是冬至，七日计划按这个节气来安排。","days":[{"day":1,"focus":"把作息稳住","rest":"第1天作息：晚上按时休息。","diet":"饮食：可以准备家常应季饭菜。","movement":"动作：晚饭后散步。","mood":"心情：给自己一段安静时间。"}]}}',
            200,
            headers: {Headers.contentTypeHeader: ['application/json']},
          );
        }
        return ResponseBody.fromString(
          '{"success":true,"data":{"title":"这一节气我做到了什么","summary":"这个冬至还没有节气打卡记录。","speak_text":"这一节气我做到了什么。","share_text":"分享","disclaimer":"以上内容仅供日常生活参考，不构成医疗诊断。"}}',
          200,
          headers: {Headers.contentTypeHeader: ['application/json']},
        );
      });

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SolarCompanionSection(client: dio))));
    await tester.pumpAndSettle();
    expect(find.text('跟着节气过日子'), findsOneWidget);
    expect(find.byKey(const Key('companion-plan-rest')), findsOneWidget);
    expect(find.byKey(const Key('companion-plan-diet')), findsOneWidget);
    expect(find.byKey(const Key('companion-plan-movement')), findsOneWidget);
    expect(find.byKey(const Key('companion-plan-mood')), findsOneWidget);
    expect(find.text('作息'), findsOneWidget);
    expect(find.text('饮食'), findsOneWidget);
    expect(find.text('动作'), findsOneWidget);
    expect(find.text('心情'), findsOneWidget);
    expect(find.text('晚上按时休息。'), findsOneWidget);
    expect(find.text('为什么这样安排'), findsOneWidget);
    expect(find.text('这一节气我做到了什么'), findsOneWidget);
    expect(find.text('语音播报'), findsOneWidget);
    expect(find.text('分享给家人'), findsOneWidget);
    expect(find.text('查看回看卡'), findsOneWidget);
    expect(find.text('年度节气回顾'), findsOneWidget);
  });
}

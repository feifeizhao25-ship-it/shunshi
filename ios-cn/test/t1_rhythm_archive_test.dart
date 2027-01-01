import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/core/network/auth_copy.dart';
import 'package:shunshi/presentation/pages/solar/annual_solar_review_page.dart';
import 'package:shunshi/presentation/pages/solar/rhythm_archive_page.dart';
import 'package:shunshi/presentation/pages/solar/solar_companion_section.dart';
import 'package:shunshi/presentation/widgets/share_poster_sheet.dart';
import 'package:shunshi/data/models/share_poster_payload.dart';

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

Dio _dio(Future<ResponseBody> Function(RequestOptions options) handler) {
  return Dio()..httpClientAdapter = _Adapter(handler);
}

ResponseBody _json(String body, {int status = 200}) => ResponseBody.fromString(
      body,
      status,
      headers: {Headers.contentTypeHeader: ['application/json']},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  test('401 统一映射为请先登录', () {
    final error = DioException(
      requestOptions: RequestOptions(path: '/x'),
      response: Response(requestOptions: RequestOptions(path: '/x'), statusCode: 401, data: {'detail': '请先登录'}),
    );
    expect(friendlyApiError(error, fallback: '服务暂不可用'), '请先登录');
  });

  testWidgets('节律档案无记录时展示真实空态并引导首条记录', (tester) async {
    final dio = _dio((options) async {
      return _json('{"success":true,"data":{"title":"个人节律档案","empty":true,"empty_title":"还没有个人节律档案","empty_message":"还没有个人节律档案。去记下今天的一件小事，或写一条睡眠、心情、精力后，这里只汇总你自己的真实记录，不会补写示例。","guide_first_record":"去记下今天的一件小事","guide_status":"去记下今天的睡眠、心情或精力","disclaimer":"以上内容仅供日常生活参考，不构成医疗诊断。"}}');
    });
    await tester.pumpWidget(MaterialApp(home: RhythmArchivePage(client: dio)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('archive-empty')), findsOneWidget);
    expect(find.text('还没有个人节律档案'), findsOneWidget);
    expect(find.textContaining('不会补写示例'), findsOneWidget);
    expect(find.text('去记下今天的一件小事'), findsOneWidget);
    expect(find.text('个人节律档案'), findsOneWidget);
  });

  testWidgets('有上一节气对照时摘要展示真实对比，不再写不做对照', (tester) async {
    final dio = _dio((options) async {
      return _json('{"success":true,"data":{"title":"个人节律档案","empty":false,"summary":"这个冬至，你记下了 1 天。已经看到你记下的状态，但前后两段还凑不齐同一项分数，所以先列出真实记录，不做对照。继续记录几天后，这里会显示前后对比。","speak_text":"回看","share_text":"分享","disclaimer":"以上内容仅供日常生活参考，不构成医疗诊断。","status_empty":false,"previous_term":{"can_compare":true,"summary":"心情：大雪平均 2分，冬至平均 4分。本节气平均比上一节气高 2分。这是你自己记下的分数，不是疗效评估。"},"streak_label":"已连续记下 1 天","milestones_empty":true,"milestones_empty_message":"还没有达到节律里程碑。"}}');
    });
    await tester.pumpWidget(MaterialApp(home: RhythmArchivePage(client: dio)));
    await tester.pumpAndSettle();
    expect(find.text('个人节律档案'), findsOneWidget);
    expect(find.textContaining('不做对照'), findsNothing);
    expect(find.byKey(const Key('archive-summary')), findsOneWidget);
    expect(find.textContaining('大雪平均 2分'), findsWidgets);
    expect(find.textContaining('冬至平均 4分'), findsWidgets);
  });

  testWidgets('节律档案 401 显示请先登录', (tester) async {
    final dio = _dio((options) async {
      return _json('{"detail":"请先登录"}', status: 401);
    });
    await tester.pumpWidget(MaterialApp(home: RhythmArchivePage(client: dio)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('archive-error')), findsOneWidget);
    expect(find.text('请先登录'), findsOneWidget);
    expect(find.textContaining('服务暂不可用'), findsNothing);
  });

  testWidgets('年度回顾 401 显示请先登录', (tester) async {
    final dio = _dio((options) async {
      return _json('{"detail":"请先登录"}', status: 401);
    });
    await tester.pumpWidget(MaterialApp(home: AnnualSolarReviewPage(client: dio)));
    await tester.pumpAndSettle();
    expect(find.text('请先登录'), findsOneWidget);
    expect(find.textContaining('暂时加载不出来'), findsNothing);
  });

  testWidgets('节气回看展示上一节气真实对照，不画示例', (tester) async {
    final dio = _dio((options) async {
      if (options.path.contains('/solar-companion/plan')) {
        return _json('{"success":true,"data":{"term":"冬至","positioning":"跟着节气过日子的自我管理陪伴","disclaimer":"以上内容仅供日常生活参考，不构成医疗诊断。","ai_generated":false,"today_checked":true,"days":[{"day":1,"focus":"把作息稳住","rest":"作息","diet":"饮食","movement":"动作","mood":"心情"}]}}');
      }
      return _json('{"success":true,"data":{"title":"这一节气我做到了什么","summary":"这个冬至，你记下了 1 天。","speak_text":"回看","share_text":"分享","disclaimer":"以上内容仅供日常生活参考，不构成医疗诊断。","status_empty":false,"can_compare_status":false,"status":{"need_more_message":"样本还不够做前后对照。"},"previous_term_empty":false,"can_compare_previous_term":true,"previous_term":{"can_compare":true,"items":[{"key":"mood","summary":"心情：大雪平均 2，冬至平均 4。这是你自己记下的分数，不是疗效评估。"}]},"streak_label":"已连续记下 1 天","milestones_empty":false,"milestones":[{"title":"记下了第一条节律记录"}],"highlights":["2026-12-23 做到了：作息"]}}');
    });
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SolarCompanionSection(client: dio))));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('companion-previous-compare')), 200);
    expect(find.byKey(const Key('companion-previous-compare')), findsOneWidget);
    expect(find.textContaining('不是疗效评估'), findsOneWidget);
    expect(find.byKey(const Key('companion-milestones')), findsOneWidget);
    expect(find.text('记下了第一条节律记录'), findsOneWidget);
  });

  testWidgets('海报渲染节气插画且文字不被裁切键存在', (tester) async {
    const payload = SharePosterPayload(
      kind: 'solar_review',
      title: '冬至回看卡',
      term: '冬至',
      summary: '这个冬至，记下了 2 天。',
      lines: ['真实打卡 2 天'],
      disclaimer: '以上内容仅供日常生活参考，不构成医疗诊断。',
      shareText: '分享',
      illustrationKey: '冬至',
    );
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SharePosterCard(payload: payload))));
    await tester.pump();
    expect(find.byKey(const Key('share-poster-card')), findsOneWidget);
    expect(find.byKey(const Key('share-poster-illustration')), findsOneWidget);
    expect(find.text('冬至回看卡'), findsOneWidget);
    expect(find.textContaining('不构成医疗诊断'), findsOneWidget);
  });
}

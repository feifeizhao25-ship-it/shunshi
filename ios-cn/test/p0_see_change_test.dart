import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/presentation/pages/constitution/constitution_timeline_page.dart';
import 'package:shunshi/presentation/pages/solar/annual_solar_review_page.dart';
import 'package:shunshi/presentation/pages/solar/solar_companion_section.dart';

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

ResponseBody _json(String body) => ResponseBody.fromString(
      body,
      200,
      headers: {Headers.contentTypeHeader: ['application/json']},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  testWidgets('节气回看在没有状态记录时展示真实空态，不画示例曲线', (tester) async {
    final dio = _dio((options) async {
      if (options.path.contains('/solar-companion/plan')) {
        return _json('{"success":true,"data":{"term":"冬至","positioning":"跟着节气过日子的自我管理陪伴","disclaimer":"以上内容仅供日常生活参考，不构成医疗诊断。","ai_generated":false,"today_checked":false,"checkin_label":"记下今天做到的事","recommend_reason":"现在是冬至，七日计划按这个节气的作息、饮食、动作和心情来安排。","days":[{"day":1,"focus":"把作息稳住","rest":"第1天作息：晚上按时休息。","diet":"饮食：可以准备家常应季饭菜。","movement":"动作：晚饭后散步。","mood":"心情：给自己一段安静时间。","recommend_reason":"现在是冬至，七日计划按这个节气的作息、饮食、动作和心情来安排。","actions":[{"key":"rest","label":"作息","text":"晚上按时休息"}]}]}}');
      }
      return _json('{"success":true,"data":{"title":"这一节气我做到了什么","summary":"这个冬至还没有节气打卡记录。回看卡只统计你真正记下的日子，不会补写示例。","speak_text":"这一节气我做到了什么。","share_text":"分享","disclaimer":"以上内容仅供日常生活参考，不构成医疗诊断。","status_empty":true,"status_empty_message":"这一段时间还没有睡眠、心情或精力记录。没有记录时不会补写示例分数，也不会画出示例曲线。","highlights":[]}}');
    });
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SolarCompanionSection(client: dio))));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('companion-reason')), findsOneWidget);
    expect(find.byKey(const Key('companion-status-empty')), findsOneWidget);
    expect(find.textContaining('不会画出示例曲线'), findsOneWidget);
    expect(find.byKey(const Key('companion-status-compare')), findsNothing);
  });

  testWidgets('打卡弹层可以勾选今天做到的小事', (tester) async {
    var posted = <String, dynamic>{};
    final dio = _dio((options) async {
      if (options.method == 'POST' && options.path.contains('/solar-companion/checkin')) {
        posted = Map<String, dynamic>.from(options.data as Map);
        return _json('{"success":true,"data":{"message":"今天做到了：作息。已经记下。"}}');
      }
      if (options.path.contains('/solar-companion/plan')) {
        return _json('{"success":true,"data":{"term":"冬至","positioning":"跟着节气过日子的自我管理陪伴","disclaimer":"以上内容仅供日常生活参考，不构成医疗诊断。","ai_generated":false,"today_checked":false,"days":[{"day":1,"rest":"作息","diet":"饮食","movement":"动作","mood":"心情","actions":[{"key":"rest","label":"作息","text":"晚上按时休息"},{"key":"diet","label":"饮食","text":"家常饭菜"}]}]}}');
      }
      return _json('{"success":true,"data":{"title":"这一节气我做到了什么","summary":"还没有记录","speak_text":"回看","share_text":"分享","status_empty":true,"status_empty_message":"没有记录时不会补写示例分数，也不会画出示例曲线。"}}');
    });
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SolarCompanionSection(client: dio))));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('companion-checkin')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('companion-checkin-title')), findsOneWidget);
    await tester.tap(find.byKey(const Key('companion-action-rest')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('companion-checkin-confirm')));
    await tester.pumpAndSettle();
    expect(posted['completed_items'], contains('rest'));
  });

  testWidgets('体质时间线叠加同期状态空态', (tester) async {
    final dio = _dio((options) async {
      return _json('{"success":true,"data":{"items":[{"result_id":"a","primary_name":"气虚质","created_at":"2026-01-01","source":"结果来自你本人提交的生活习惯自测记录。","disclaimer":"仅供参考，不构成医疗诊断","status":{"empty":true,"empty_message":"这次自测前后还没有睡眠、心情或精力记录。没有记录时不展示示例状态。"}}],"count":1,"empty":false,"can_compare":false,"comparison":null,"need_more_message":"再完成一次自测后，可以查看前后对比。","disclaimer":"仅供参考，不构成医疗诊断","source":"结果来自你本人提交的生活习惯自测记录。","status_overlay_message":"这些自测前后还没有睡眠、心情或精力记录。写下每日状态后，时间线会叠上同期真实记录，不会补写示例。"}}');
    });
    await tester.pumpWidget(MaterialApp(home: ConstitutionTimelinePage(client: dio)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('timeline-status-overlay')), findsOneWidget);
    expect(find.textContaining('不展示示例状态'), findsOneWidget);
  });

  testWidgets('年度节气回顾没有记录时显示真实空态', (tester) async {
    final dio = _dio((options) async {
      return _json('{"success":true,"data":{"title":"2026年节气回顾","empty":true,"empty_title":"还没有可回顾的节气记录","empty_message":"2026 年还没有节气打卡或状态记录。年度回顾只汇总你真正记下的内容，不会补写示例，也不会画出示例曲线。","terms":[],"disclaimer":"以上内容仅供日常生活参考，不构成医疗诊断。"}}');
    });
    await tester.pumpWidget(MaterialApp(home: AnnualSolarReviewPage(client: dio)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('annual-empty')), findsOneWidget);
    expect(find.text('还没有可回顾的节气记录'), findsOneWidget);
    expect(find.textContaining('不会补写示例'), findsOneWidget);
  });
}

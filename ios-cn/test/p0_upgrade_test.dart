import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/presentation/pages/constitution/constitution_timeline_page.dart';
import 'package:shunshi/presentation/pages/diet/ingredient_scan_page.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  testWidgets('节气陪伴卡展示七日计划、一键打卡和回看入口', (tester) async {
    final dio = _dio((options) async {
      if (options.path.contains('/solar-companion/plan')) {
        return ResponseBody.fromString(
          '{"success":true,"data":{"term":"冬至","positioning":"跟着节气过日子的自我管理陪伴","disclaimer":"以上内容仅供日常生活参考，不构成医疗诊断。","ai_generated":false,"today_checked":false,"days":[{"day":1,"focus":"把作息稳住","rest":"第1天作息：晚上按时休息。","diet":"饮食：可以准备家常应季饭菜。","movement":"动作：晚饭后散步。","mood":"心情：给自己一段安静时间。"}]}}',
          200,
          headers: {Headers.contentTypeHeader: ['application/json']},
        );
      }
      return ResponseBody.fromString(
        '{"success":true,"data":{"title":"这一节气我做到了什么","summary":"这个冬至还没有节气打卡记录。回看卡只统计你真正记下的日子，不会补写示例。","speak_text":"这一节气我做到了什么。","share_text":"分享","disclaimer":"以上内容仅供日常生活参考，不构成医疗诊断。"}}',
        200,
        headers: {Headers.contentTypeHeader: ['application/json']},
      );
    });

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SolarCompanionSection(client: dio))));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('solar-companion-card')), findsOneWidget);
    expect(find.text('跟着节气过日子'), findsOneWidget);
    expect(find.text('记下今天做到的事'), findsOneWidget);
    expect(find.text('这一节气我做到了什么'), findsOneWidget);
    expect(find.text('语音播报'), findsOneWidget);
    expect(find.text('分享给家人'), findsOneWidget);
    expect(find.textContaining('不构成医疗诊断'), findsWidgets);
  });

  testWidgets('体质时间线没有历史时显示空态，不展示示例结果', (tester) async {
    final dio = _dio((options) async {
      return ResponseBody.fromString(
        '{"success":true,"data":{"items":[],"count":0,"empty":true,"empty_title":"还没有自测记录","empty_message":"完成至少一次生活习惯自测后，这里会显示你自己的记录。没有历史时不会展示示例结果。","can_compare":false,"comparison":null,"disclaimer":"仅供参考，不构成医疗诊断","source":"结果来自你本人提交的生活习惯自测记录。"}}',
        200,
        headers: {Headers.contentTypeHeader: ['application/json']},
      );
    });
    await tester.pumpWidget(MaterialApp(home: ConstitutionTimelinePage(client: dio)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('timeline-empty')), findsOneWidget);
    expect(find.text('还没有自测记录'), findsOneWidget);
    expect(find.textContaining('不会展示示例结果'), findsOneWidget);
    expect(find.text('仅供参考，不构成医疗诊断'), findsOneWidget);
  });

  testWidgets('两次自测后展示时间线对比', (tester) async {
    final dio = _dio((options) async {
      return ResponseBody.fromString(
        '{"success":true,"data":{"items":[{"result_id":"a","primary_name":"气虚质","created_at":"2026-01-01","source":"结果来自你本人提交的生活习惯自测记录。","disclaimer":"仅供参考，不构成医疗诊断"},{"result_id":"b","primary_name":"平和质","created_at":"2026-06-01","source":"结果来自你本人提交的生活习惯自测记录。","disclaimer":"仅供参考，不构成医疗诊断"}],"count":2,"empty":false,"can_compare":true,"comparison":{"summary":"上次主要倾向是气虚质，这次是平和质。"},"disclaimer":"仅供参考，不构成医疗诊断","source":"结果来自你本人提交的生活习惯自测记录。"}}',
        200,
        headers: {Headers.contentTypeHeader: ['application/json']},
      );
    });
    await tester.pumpWidget(MaterialApp(home: ConstitutionTimelinePage(client: dio)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('timeline-compare')), findsOneWidget);
    expect(find.textContaining('上次主要倾向是气虚质'), findsOneWidget);
  });

  testWidgets('识食材结果页展示当季节气搭配并可跳转食谱', (tester) async {
    final dio = _dio((options) async {
      return ResponseBody.fromString(
        '{"success":true,"data":{"recognized":"枸杞","found_in_database":true,"ingredient":{"name_cn":"枸杞","cooking_tips":"泡茶、煮粥均可","tcm":{"nature":"平","flavor":"甘"}},"disclaimer":"营养及中医属性仅作一般信息参考，不能替代医生或营养师建议","seasonal_pairing":{"title":"当季节气搭配","term":"冬至","advice":"现在是冬至。可以把枸杞和当季常见的山药放在同一餐里。","alternatives":["山药","白菜"],"recipe":{"id":"yam_coix_porridge","name":"山药粥","path":"/recipe-detail/yam_coix_porridge"},"audience_notes":[],"disclaimer":"搭配建议只作日常饮食参考，不构成医疗诊断。","source":"搭配来自暖时禾节气生活资料与现有食谱条目","review_status":"待审核"}}}',
        200,
        headers: {Headers.contentTypeHeader: ['application/json']},
      );
    });
    await tester.pumpWidget(MaterialApp(home: IngredientScanPage(client: dio)));
    await tester.enterText(find.byKey(const Key('scan-note')), '枸杞');
    await tester.tap(find.byKey(const Key('scan-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('seasonal-pairing-card')), findsOneWidget);
    expect(find.text('当季节气搭配'), findsOneWidget);
    expect(find.textContaining('可替换食材'), findsOneWidget);
    expect(find.byKey(const Key('open-seasonal-recipe')), findsOneWidget);
    expect(find.textContaining('待审核'), findsOneWidget);
  });
}

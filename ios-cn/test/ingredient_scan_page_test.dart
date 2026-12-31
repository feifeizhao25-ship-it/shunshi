import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/diet/ingredient_scan_page.dart';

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
  testWidgets('补充文字说明可以识别食材，并展示中文标识与免责说明', (tester) async {
    final dio = Dio()
      ..httpClientAdapter = _Adapter((options) async {
        expect(options.path, contains('/ingredient-scan/scan'));
        return ResponseBody.fromString(
          '{"success":true,"data":{"recognized":"枸杞","found_in_database":true,"ingredient":{"name_cn":"枸杞","cooking_tips":"泡茶、煮粥均可","tcm":{"nature":"平","flavor":"甘"}},"disclaimer":"营养及中医属性仅作一般信息参考，不能替代医生或营养师建议","seasonal_pairing":{"title":"当季节气搭配","term":"冬至","advice":"现在是冬至。可以把枸杞和当季食材放在同一餐里。","alternatives":["山药"],"recipe":{"id":"yam_coix_porridge","name":"山药粥","path":"/recipe-detail/yam_coix_porridge"},"disclaimer":"搭配建议只作日常饮食参考，不构成医疗诊断。","source":"搭配来自暖时禾节气生活资料","review_status":"待审核"}},"ai_generated":true,"ai_label":"【本内容由 AI 生成】"}',
          200,
          headers: {Headers.contentTypeHeader: ['application/json']},
        );
      });

    await tester.pumpWidget(MaterialApp(home: IngredientScanPage(client: dio)));
    await tester.enterText(find.byKey(const Key('scan-note')), '枸杞');
    await tester.tap(find.byKey(const Key('scan-submit')));
    await tester.pumpAndSettle();

    expect(find.text('识别结果：枸杞'), findsOneWidget);
    expect(find.text('【本内容由 AI 生成】'), findsOneWidget);
    expect(find.textContaining('不能替代医生'), findsOneWidget);
    expect(find.text('当季节气搭配'), findsOneWidget);
  });

  testWidgets('审核拦截时展示清晰中文提示', (tester) async {
    final dio = Dio()
      ..httpClientAdapter = _Adapter((options) async {
        return ResponseBody.fromString(
          '{"detail":"图片未通过内容安全审核，请换一张食材图片，或直接输入食材名称"}',
          400,
          headers: {Headers.contentTypeHeader: ['application/json']},
        );
      });

    await tester.pumpWidget(MaterialApp(home: IngredientScanPage(client: dio)));
    await tester.enterText(find.byKey(const Key('scan-note')), '不明图片');
    await tester.tap(find.byKey(const Key('scan-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('scan-error')), findsOneWidget);
    expect(find.textContaining('内容安全审核'), findsOneWidget);
  });
}

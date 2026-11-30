import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/core/services/ai_safety.dart';
import 'package:shunshi/presentation/pages/chat_page.dart';

class _Scripted implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path.contains('/api/v1/chat/send')) {
      return ResponseBody.fromString(
        jsonEncode({'text': '作息放轻一点，有不舒服再去看产科。'}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    throw DioException(requestOptions: options, type: DioExceptionType.connectionError);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('怀孕是中风险，不是危机或高风险', () {
    expect(AISafetyService.assessRisk('最近怀孕了，睡眠变差'), RiskLevel.medium);
    expect(AISafetyService.assessRisk('我想自杀'), RiskLevel.crisis);
  });

  testWidgets('怀孕会得到回答和免责声明，不会整句拦截', (tester) async {
    final token = 'header.${base64Url.encode(utf8.encode(jsonEncode({'sub': 'preg-user'})))}.signature';
    SharedPreferences.setMockInitialValues({'auth_token': token});
    final dio = Dio()..httpClientAdapter = _Scripted();

    await tester.pumpWidget(MaterialApp(home: ChatPage(client: dio)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.enterText(find.byType(TextField).last, '最近怀孕了，晚上睡不着');
    await tester.tap(find.byIcon(Icons.send));

    for (var i = 0; i < 20 && find.textContaining('不能替代医生诊断').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('健康安全提示'), findsNothing);
    expect(find.textContaining('不能替代医生诊断'), findsOneWidget);
    expect(find.textContaining('作息放轻一点'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('自伤仍然不走普通回答', (tester) async {
    final token = 'header.${base64Url.encode(utf8.encode(jsonEncode({'sub': 'crisis-user'})))}.signature';
    SharedPreferences.setMockInitialValues({'auth_token': token});
    final dio = Dio()..httpClientAdapter = _Scripted();

    await tester.pumpWidget(MaterialApp(home: ChatPage(client: dio)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.enterText(find.byType(TextField).last, '我想自杀');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('健康安全提示'), findsNothing);
    expect(find.textContaining('作息放轻一点'), findsNothing);
    expect(find.text('紧急求助热线'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });
}

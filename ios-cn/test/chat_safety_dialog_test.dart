import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/presentation/pages/chat_page.dart';

class _Offline implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException(requestOptions: options, type: DioExceptionType.connectionError);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('点「我知道了」只关闭健康安全提示，对话页和底栏还在', (tester) async {
    final token = 'header.${base64Url.encode(utf8.encode(jsonEncode({'sub': 'safety-user'})))}.signature';
    SharedPreferences.setMockInitialValues({'auth_token': token});
    final dio = Dio()..httpClientAdapter = _Offline();

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (_) => ChatPage(client: dio),
          ),
        ),
        bottomNavigationBar: const BottomNavigationBar(
          items: [
            BottomNavigationBarItem(icon: Icon(Icons.forum_outlined), label: '对话'),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, '开刀之后怎么休息');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(find.text('健康安全提示'), findsOneWidget);
    expect(find.byType(ChatPage), findsOneWidget);

    await tester.tap(find.byKey(const Key('safety-notice-ack')));
    await tester.pumpAndSettle();

    expect(find.text('健康安全提示'), findsNothing);
    expect(find.text('开刀之后怎么休息'), findsOneWidget);
    expect(find.byType(ChatPage), findsOneWidget);
    expect(find.text('对话'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}

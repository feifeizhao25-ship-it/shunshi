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

  Future<void> pumpChat(WidgetTester tester, {required double keyboard}) async {
    SharedPreferences.setMockInitialValues({'auth_token': 'local-test'});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewInsets);
    final dio = Dio()..httpClientAdapter = _Offline();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChatPage(client: dio),
          bottomNavigationBar: const SizedBox(height: 56, child: Center(child: Text('聊天'))),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  void expectDisclaimerClearOfInput(WidgetTester tester) {
    final disclaimer = tester.getRect(find.byKey(const Key('chat-ai-disclaimer')));
    final input = tester.getRect(find.byType(TextField).first);
    expect(disclaimer.bottom, lessThanOrEqualTo(input.top + 0.5));
    expect(disclaimer.overlaps(input), isFalse);
    expect(find.textContaining('内容由AI生成'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }

  testWidgets('keyboard closed keeps disclaimer above the input', (tester) async {
    await pumpChat(tester, keyboard: 0);
    expectDisclaimerClearOfInput(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('keyboard open keeps disclaimer above the input', (tester) async {
    await pumpChat(tester, keyboard: 336);
    expectDisclaimerClearOfInput(tester);
    final disclaimer = tester.getRect(find.byKey(const Key('chat-ai-disclaimer')));
    expect(disclaimer.bottom, lessThanOrEqualTo(844 - 336 + 0.5));
    await tester.pumpWidget(const SizedBox());
  });
}

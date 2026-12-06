// iOS 节气页对齐安卓 c98ed1d / 929d312，并修正离线插图：
// 1) 服务端明确给了空数据时，显示中文空状态和重试；
// 2) 底栏根页面不显示会 pop 掉最后一页的返回键；
// 3) 请求失败时插图跟本地节气表，不显示立春；
// 4) 人群提示 audience_notes 会画出来。
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shunshi/core/solar_term/solar_term_table.dart';
import 'package:shunshi/presentation/pages/solar/solar_term_page_v2.dart';

class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this._handler);
  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) {
    return _handler(options);
  }
}

Dio _dio(Future<ResponseBody> Function(RequestOptions options) handler) {
  final dio = Dio();
  dio.httpClientAdapter = _ScriptedAdapter(handler);
  return dio;
}

ResponseBody _json(String body, {int status = 200}) {
  return ResponseBody.fromString(
    body,
    status,
    headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
  );
}

Widget _app(String initial, Dio client) {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/solar', builder: (_, __) => SolarTermPageV2(client: client)),
      GoRoute(
        path: '/from',
        builder: (context, __) => Scaffold(
          body: Center(child: TextButton(onPressed: () => context.push('/solar'), child: const Text('上一页'))),
        ),
      ),
    ],
  );
  return MaterialApp.router(routerConfig: router);
}

Finder get _topBack => find.byIcon(Icons.arrow_back_ios_new);

void main() {
  testWidgets('底栏根页面：空数据时不显示返回键，并给出中文空状态', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = _dio((_) async => _json('{"data":{}}'));
    await tester.pumpWidget(_app('/solar', client));
    await tester.pumpAndSettle();
    expect(_topBack, findsNothing);
    expect(find.text('暂时没有节气内容，请稍后再来看看。'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    expect(find.text('立春'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('请求失败：插图标题跟本地节气表，不显示立春', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = _dio((options) async {
      throw DioException(requestOptions: options, type: DioExceptionType.connectionError);
    });
    await tester.pumpWidget(_app('/solar', client));
    await tester.pumpAndSettle();
    final local = currentSolarTermName();
    expect(local, isNotNull);
    expect(find.text('节气内容加载失败，请检查网络后重试。'), findsOneWidget);
    expect(find.text(local!), findsOneWidget);
    expect(find.byKey(const Key('solar-offline-cover')), findsOneWidget);
    expect(find.byKey(const Key('solar-offline-art')), findsOneWidget);
    if (local != '立春') expect(find.text('立春'), findsNothing);
    expect(_topBack, findsNothing);
  });

  testWidgets('人群提示会显示；从上一页进入才有返回键', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = _dio((_) async => _json(
          '{"data":{"current":{"name":"小雪"},"audience_notes":["孕期请先看医生，再决定是否跟做。"]}}',
        ));
    await tester.pumpWidget(_app('/from', client));
    await tester.pumpAndSettle();
    await tester.tap(find.text('上一页'));
    await tester.pumpAndSettle();
    expect(find.text('孕期请先看医生，再决定是否跟做。'), findsOneWidget);
    expect(_topBack, findsOneWidget);
    await tester.tap(_topBack);
    await tester.pumpAndSettle();
    expect(find.text('上一页'), findsOneWidget);
    expect(find.byType(SolarTermPageV2), findsNothing);
  });
}

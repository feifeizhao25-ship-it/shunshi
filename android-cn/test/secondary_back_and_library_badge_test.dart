import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/data/storage/storage_manager.dart';
import 'package:shunshi/presentation/pages/constitution/constitution_timeline_page.dart';
import 'package:shunshi/presentation/pages/diet/ingredient_scan_page.dart';
import 'package:shunshi/presentation/pages/library/wellness_library_page.dart';
import 'package:shunshi/presentation/pages/solar/annual_solar_review_page.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.body);
  final String body;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    return ResponseBody.fromString(body, 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

Dio _dio(String body) {
  final dio = Dio(BaseOptions(baseUrl: 'https://local.test'));
  dio.httpClientAdapter = _Adapter(body);
  return dio;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'auth_token': 'local-test'});
    await StorageManager.init();
  });

  Future<void> pumpRouted(WidgetTester tester, String path, Widget page) async {
    final router = GoRouter(
      initialLocation: path,
      routes: [
        GoRoute(path: '/today', builder: (_, __) => const Scaffold(body: Text('今日首页'))),
        GoRoute(path: path, builder: (_, __) => page),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  }

  testWidgets('年度节气回顾直达时返回按钮回到今日', (tester) async {
    await pumpRouted(
      tester,
      '/solar-annual-review',
      AnnualSolarReviewPage(client: _dio(jsonEncode({
        'success': true,
        'data': {'empty': true, 'empty_title': '还没有可回顾的节气记录', 'empty_message': '年度回顾只汇总你真正记下的内容。'},
      }))),
    );
    expect(find.byTooltip('返回'), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('今日首页'), findsOneWidget);
  });

  testWidgets('体质变化时间线直达时返回按钮回到今日', (tester) async {
    await pumpRouted(
      tester,
      '/constitution-timeline',
      ConstitutionTimelinePage(client: _dio(jsonEncode({
        'success': true,
        'data': {'empty': true, 'items': [], 'empty_title': '还没有自测记录'},
      }))),
    );
    expect(find.byTooltip('返回'), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('今日首页'), findsOneWidget);
  });

  testWidgets('拍照识食材页有返回按钮', (tester) async {
    await pumpRouted(tester, '/ingredient-scan', const IngredientScanPage());
    expect(find.byTooltip('返回'), findsOneWidget);
    expect(find.text('拍照识食材'), findsOneWidget);
  });

  testWidgets('养生文库未审核条目显示待审核标签', (tester) async {
    final dio = _dio(jsonEncode({
      'success': true,
      'data': {
        'items': [
          {'id': 'c1', 'title': '热粥', 'description': '晚饭喝一碗热粥', 'type': 'food', 'category': '饮食', 'review_status': '待审核'},
        ],
        'total': 1,
      },
    }));
    await tester.pumpWidget(MaterialApp(home: WellnessLibraryPage(client: dio)));
    await tester.pumpAndSettle();
    expect(find.text('热粥'), findsOneWidget);
    expect(find.text('待审核'), findsWidgets);
  });
}

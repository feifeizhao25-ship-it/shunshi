// SEASONS (international Shunshi) Solar page, same class of problem as shunshi #220 (android-cn):
// 1) no data / request failed -> an English empty or error state with Retry, never an invented
//    "Seasonal Transition" term or a bare placeholder;
// 2) as the bottom-bar root page there is no back button (it popped the last page -> black screen);
//    when opened from another page the back button still goes back.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:seasons/core/theme/app_localizations.dart';
import 'package:seasons/presentation/pages/solar/solar_term_page_v2.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Serves a canned response (or a connection error) for every request.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.body, {this.fail = false});
  Object? body;
  bool fail;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    calls++;
    if (fail) {
      throw DioException.connectionError(requestOptions: options, reason: 'offline');
    }
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

Dio _dio(_FakeAdapter a) => Dio(BaseOptions(baseUrl: 'http://test.invalid'))..httpClientAdapter = a;

Widget _app(String initial, Dio dio) {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/solar', builder: (_, __) => SolarTermPageV2(dio: dio)),
      GoRoute(
        path: '/from',
        builder: (context, __) => Scaffold(
          body: Center(
            child: TextButton(onPressed: () => context.push('/solar'), child: const Text('Previous page')),
          ),
        ),
      ),
    ],
  );
  return MaterialApp.router(
    routerConfig: router,
    locale: const Locale('en'),
    supportedLocales: const [Locale('en')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      DefaultMaterialLocalizations.delegate,
      DefaultWidgetsLocalizations.delegate,
    ],
  );
}

Finder get _topBack => find.descendant(of: find.byType(AppBar), matching: find.byIcon(Icons.arrow_back_ios_new));

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

final _cjk = RegExp(r'[\u4e00-\u9fff]');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('server returns nothing: English empty state with Retry, no invented term', (tester) async {
    _phone(tester);
    final adapter = _FakeAdapter(<String, dynamic>{});
    await tester.pumpWidget(_app('/solar', _dio(adapter)));
    await _settle(tester);
    expect(find.text(solarEmptyText), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Seasonal Transition'), findsNothing);
    expect(find.text('Current Solar Term'), findsNothing);
    expect(_cjk.hasMatch(solarEmptyText + solarLoadFailedText), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bottom-bar root page: no back button, page is not popped', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('/solar', _dio(_FakeAdapter(<String, dynamic>{}))));
    await _settle(tester);
    expect(_topBack, findsNothing);
    expect(find.byIcon(Icons.arrow_back), findsNothing);
    expect(find.byType(SolarTermPageV2), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('request fails: error state, and Retry loads the content', (tester) async {
    _phone(tester);
    final adapter = _FakeAdapter(null, fail: true);
    await tester.pumpWidget(_app('/solar', _dio(adapter)));
    await _settle(tester);
    expect(find.text(solarLoadFailedText), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    adapter
      ..fail = false
      ..body = {
        'data': {
          'current': {'name': 'Dahan', 'name_en': 'Great Cold', 'date': '2027-01-20'},
          'wellness_plan': <String, dynamic>{},
        },
      };
    await tester.tap(find.text('Retry'));
    await _settle(tester);
    expect(find.text(solarLoadFailedText), findsNothing);
    expect(find.text(solarEmptyText), findsNothing);
    expect(find.text('Retry'), findsNothing);
    expect(adapter.calls, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opened from another page: back button is there and goes back', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('/from', _dio(_FakeAdapter(<String, dynamic>{}))));
    await _settle(tester);
    await tester.tap(find.text('Previous page'));
    await _settle(tester);
    expect(_topBack, findsOneWidget);
    await tester.tap(_topBack);
    await _settle(tester);
    expect(find.text('Previous page'), findsOneWidget);
    expect(find.byType(SolarTermPageV2), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/data/content/dedicated_image_map.dart';
import 'package:shunshi/presentation/pages/diet/ingredient_scan_page.dart';
import 'package:shunshi/presentation/pages/library/wellness_library_page.dart';
import 'package:shunshi/presentation/widgets/illustrated_widgets.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._payload);

  final Map<String, dynamic> _payload;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(_payload),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('resolveLibraryCardAssets assigns unique subject-matched local images distinct from header', () {
    final items = <Map<String, dynamic>>[
      {'id': 'kb-1', 'title': '冬日安眠作息指南', 'category': 'sleep', 'summary': '规律睡眠'},
      {'id': 'kb-2', 'title': '午休时长与夜间入睡', 'category': 'sleep', 'summary': '睡眠节奏'},
      {'id': 'kb-3', 'title': '陈皮普洱茶饮冲泡参考', 'category': 'nutrition', 'summary': '日常代茶饮'},
      {'id': 'kb-4', 'title': '山药红枣粥家常做法', 'category': 'nutrition', 'summary': '温热食谱'},
      {'id': 'kb-5', 'title': '八段锦晨练舒展要点', 'category': 'movement', 'summary': '温和运动'},
      {'id': 'kb-6', 'title': '十分钟静心呼吸放松', 'category': 'mindfulness', 'summary': '情绪舒缓'},
      {'id': 'kb-7', 'title': '小寒节气起居与饮食', 'category': 'seasonal', 'summary': '节气养生'},
      {'id': 'kb-8', 'title': '未分类养生日常随笔甲', 'category': null, 'summary': ''},
      {'id': 'kb-9', 'title': '未分类养生日常随笔乙', 'category': '', 'summary': ''},
      {'id': 'kb-10', 'title': '足三里日常按揉位置参考', 'category': 'acupoint', 'summary': '穴位参考'},
    ];

    final assets = resolveLibraryCardAssets(items, headerAsset: ShunshiArt.libraryCover);
    expect(assets.length, items.length);
    expect(assets.toSet().length, items.length);
    expect(assets, isNot(contains(ShunshiArt.libraryCover)));
    for (final path in assets) {
      expect(File(path).existsSync(), isTrue, reason: 'missing asset: $path');
    }
  });

  testWidgets('WellnessLibraryPage renders distinct images for header and every article card', (tester) async {
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost'));
    dio.httpClientAdapter = _StubAdapter({
      'success': true,
      'data': {
        'items': [
          {'id': 'art-1', 'title': '冬季规律作息参考', 'category': 'sleep', 'summary': '早睡晚起'},
          {'id': 'art-2', 'title': '温润红枣银耳羹', 'category': 'nutrition', 'summary': '家常食谱'},
          {'id': 'art-3', 'title': '饭后温和散步建议', 'category': 'movement', 'summary': '适度活动'},
          {'id': 'art-4', 'title': '日常通用养生笔记', 'category': 'general', 'summary': '平和调养'},
        ],
      },
    });

    await tester.pumpWidget(MaterialApp(home: WellnessLibraryPage(client: dio)));
    await tester.pumpAndSettle();

    final cards = tester.widgetList<LibraryCard>(find.byType(LibraryCard)).toList();
    expect(cards.length, 4);
    final cardAssets = cards.map((c) => c.asset).toList();
    expect(cardAssets.toSet().length, 4);
    expect(cardAssets, isNot(contains(ShunshiArt.libraryCover)));
  });

  testWidgets('IngredientScanPage shows seasonal sample visual guide when idle and fills note on tap', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(home: IngredientScanPage()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ingredient-scan-guide')), findsOneWidget);
    expect(find.text('拍摄小贴士'), findsOneWidget);
    expect(find.text('当季常见食材参考'), findsOneWidget);

    await tester.tap(find.byKey(const Key('scan-sample-山药')));
    await tester.pump();

    final field = tester.widget<TextField>(find.byKey(const Key('scan-note')));
    expect(field.controller?.text, '山药');
  });

  test('fixed UI pages contain zero old brand name or Check-in labels', () {
    final filesToCheck = [
      'lib/presentation/pages/splash/splash_page.dart',
      'lib/presentation/pages/meditation/meditation_focus_page.dart',
      'lib/presentation/pages/achievement/achievement_page.dart',
      'lib/presentation/pages/achievement/achievement_page_v2.dart',
      'lib/presentation/pages/wellness/wellness_home_page.dart',
      'lib/presentation/pages/checkin/daily_checkin_page.dart',
      'lib/presentation/pages/checkin/daily_checkin_v2.dart',
    ];
    for (final rel in filesToCheck) {
      final f = File(rel);
      if (!f.existsSync()) continue;
      final text = f.readAsStringSync();
      final badBrand = RegExp(r'顺时(?!针)').allMatches(text);
      expect(badBrand, isEmpty, reason: 'Found old brand name in $rel');
      expect(text.contains("Text('Check-in'"), isFalse, reason: 'Found Check-in in $rel');
      expect(text.contains("Text('Complete Check-in'"), isFalse, reason: 'Found Complete Check-in in $rel');
    }
  });
}

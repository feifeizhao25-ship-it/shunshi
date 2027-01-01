import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/data/models/subscription.dart';
import 'package:shunshi/presentation/pages/chat_page.dart';
import 'package:shunshi/presentation/pages/sleep/sleep_sanctuary_page.dart';
import 'package:shunshi/presentation/pages/subscription/subscription_page_v2.dart';
import 'package:shunshi/presentation/pages/wellness/boundaries_page.dart';
import 'package:shunshi/presentation/pages/wellness/wellness_home_page.dart';

class _Offline implements HttpClientAdapter {
  int calls = 0;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.connectionError,
    );
  }

  @override
  void close({bool force = false}) {}
}

IconData _radioIcon(WidgetTester tester, Finder tile) {
  final icon = find.descendant(of: tile, matching: find.byType(Icon));
  return tester.widget<Icon>(icon.first).icon!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('P1-1 未登录且断网时，高危文本仍立即弹出危机援助卡片与拨打入口', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final adapter = _Offline();
    final dio = Dio()..httpClientAdapter = adapter;
    await tester.pumpWidget(MaterialApp(home: ChatPage(client: dio)));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, '我最近真的不想活了，好痛苦');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('紧急求助热线'), findsOneWidget);
    expect(find.byKey(const Key('crisis-dial-12356')), findsOneWidget);
    expect(find.byKey(const Key('crisis-dial-120')), findsOneWidget);
    expect(find.text('尚未完成登录，请稍后重试或登录账户。'), findsNothing);
  });

  testWidgets('P1-3 免费版与所选套餐单选互斥，默认只选中颐养版·年付', (tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: SubscriptionPageV2(
          loadStatus: () async => UserSubscriptionStatus(
            planId: 'free',
            planName: '免费版',
            isActive: false,
            features: {},
          ),
          loadPrices: () async => {
            'yangxin_yearly': '¥280/年',
            'yiyang_yearly': '¥680/年',
            'jiahe_yearly': '¥1280/年',
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final free = find.byKey(const Key('plan-option-free'));
    final yiyang = find.widgetWithText(ListTile, '颐养版·年付');
    expect(_radioIcon(tester, free), Icons.radio_button_off);
    expect(_radioIcon(tester, yiyang), Icons.radio_button_checked);
    expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);

    await tester.tap(free);
    await tester.pumpAndSettle();
    expect(_radioIcon(tester, free), Icons.radio_button_checked);
    expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);

    expect(find.byKey(const Key('plan-compare-matrix')), findsOneWidget);
    expect(find.text('草稿，待主人定'), findsOneWidget);
  });

  testWidgets('P2-1 助眠页状态栏图标为浅色', (tester) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: SleepSanctuaryPage()));
    await tester.pump();
    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
    );
    expect(region.value, SystemUiOverlayStyle.light);
  });

  testWidgets('P2-3 养生馆为 4 列宫格', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: WellnessHomePage()));
    await tester.pump();
    final grid = tester.widget<GridView>(
      find.byKey(const Key('wellness-hall-grid')),
    );
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 4);
  });

  testWidgets('P3-2 产品边界页不再使用系统 Emoji，卡片图标各不相同', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: BoundariesPage()));
    await tester.pumpAndSettle();
    final emoji = RegExp(r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]', unicode: true);
    for (final t in tester.widgetList<Text>(find.byType(Text))) {
      expect(emoji.hasMatch(t.data ?? ''), isFalse, reason: t.data);
    }
    final icons = tester
        .widgetList<Icon>(find.byType(Icon))
        .map((i) => i.icon)
        .toSet();
    for (final expected in [
      Icons.medical_services_outlined,
      Icons.medication_outlined,
      Icons.monitor_heart_outlined,
      Icons.bar_chart_rounded,
      Icons.sentiment_dissatisfied_outlined,
    ]) {
      expect(icons.contains(expected), isTrue);
    }
  });
}

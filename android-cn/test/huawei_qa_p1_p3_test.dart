import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/core/router/app_router.dart';
import 'package:shunshi/data/storage/storage_manager.dart';
import 'package:shunshi/main.dart';
import 'package:shunshi/presentation/pages/about/about_page.dart';
import 'package:shunshi/presentation/pages/login/login_page.dart';
import 'package:shunshi/data/models/subscription.dart';
import 'package:shunshi/presentation/pages/subscription/subscription_page_v2.dart';
import 'package:shunshi/presentation/pages/wellness/wellness_home_page.dart';
import 'package:shunshi/presentation/widgets/error_boundary.dart';

/// 华为真机实测 P1–P3 回归。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageManager.init();
  });

  testWidgets('P1-1 Debug 冷启动不触发 !_dirty / Duplicate GlobalKey，也不落入 CalmErrorCard', (tester) async {
    final errors = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details.exceptionAsString());
    };
    addTearDown(() => FlutterError.onError = previous);

    tester.view.physicalSize = const Size(1316, 2832);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ProviderScopelessApp());
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    final joined = errors.join('\n');
    expect(joined.contains('_dirty'), isFalse, reason: joined);
    expect(joined.contains('Duplicate GlobalKey'), isFalse, reason: joined);
    expect(find.byType(CalmErrorCard), findsNothing);
    expect(find.text('这一块暂时显示不出来。请返回后再试一次。'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('P2-1 养生馆为 4×2 八宫格，并含拍照识食材；P2-3 饮食用中式饭碗', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: WellnessHomePage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));

    final grid = tester.widget<GridView>(find.byKey(const Key('wellness-hall-grid')));
    final delegate = grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 4);
    expect(find.text('拍照识食材'), findsOneWidget);
    expect(find.text('体质调养'), findsOneWidget);
    expect(find.byIcon(Icons.rice_bowl_rounded), findsOneWidget);
    expect(find.byIcon(Icons.restaurant_rounded), findsNothing);

    await tester.scrollUntilVisible(
      find.byKey(const Key('wellness-entry-sleep-sanctuary')),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('助眠空间'), findsOneWidget);
    expect(find.text('养生日记'), findsOneWidget);
  });

  testWidgets('P3-1 关于页文案为「十二时辰作息提醒」，并有产品边界说明入口', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AboutPage()));
    await tester.pump();
    expect(find.text('十二时辰作息提醒'), findsOneWidget);
    expect(find.text('十二时辰只作息提醒'), findsNothing);
    expect(find.text('产品边界说明'), findsOneWidget);
  });

  testWidgets('P3-2 登录页 Logo 在状态栏下保留额外顶部留白', (tester) async {
    tester.view.physicalSize = const Size(1316, 2832);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 120);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: LoginPage()));
    await tester.pump();
    final logo = find.byWidgetPredicate(
      (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == 'assets/images/brand_mark.png',
    );
    expect(logo, findsOneWidget);
    final top = tester.getTopLeft(logo).dy;
    // 状态栏 40dp + 额外留白，Logo 顶部应明显低于状态栏。
    expect(top, greaterThan(40 + 16));
  });

  testWidgets('P3-3 四档权益对比中「每天200次」单行显示且相邻列有间距', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SubscriptionPageV2(
      loadStatus: () async => UserSubscriptionStatus(planId: 'free', planName: '免费版', isActive: false, features: {}),
      loadPlans: () async => [
        SubscriptionPlan(id: 'yiyang_yearly', tier: 'yiyang', name: '颐养版年付', priceCents: 68000, periodName: '365天', description: '测试', features: {}, isRecommended: true),
      ],
    )));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final cells = find.text('每天200次');
    expect(cells, findsNWidgets(2));
    final a = tester.getRect(cells.at(0));
    final b = tester.getRect(cells.at(1));
    expect(a.height, lessThan(22));
    expect(b.left - a.right, greaterThan(4));
  });

  test('路由已注册拍照识食材、助眠空间、养生日记与产品边界', () {
    final paths = <String>{};
    void walk(List<RouteBase> routes) {
      for (final r in routes) {
        if (r is GoRoute) paths.add(r.path);
        walk(r.routes);
      }
    }
    walk(AppRouter.router.configuration.routes);
    expect(paths, containsAll(['/ingredient-scan', '/sleep-sanctuary', '/diary', '/boundaries']));
  });
}

/// 与 main() 相同的根组件。
class ProviderScopelessApp extends StatelessWidget {
  const ProviderScopelessApp({super.key});

  @override
  Widget build(BuildContext context) => const ShunshiApp();
}

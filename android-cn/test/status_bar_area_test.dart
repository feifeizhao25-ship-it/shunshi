import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/data/storage/storage_manager.dart';
import 'package:shunshi/presentation/pages/library/wellness_library_page.dart';
import 'package:shunshi/presentation/pages/login/login_page.dart';
import 'package:shunshi/presentation/pages/profile/profile_page_v2.dart';
import 'package:shunshi/presentation/pages/wellness/wellness_home_page.dart';
import 'package:shunshi/presentation/widgets/status_bar_area.dart';

Future<void> _pump(WidgetTester tester, Widget page, Brightness b) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 32);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: ThemeData(brightness: b), home: page));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageManager.init();
  });

  test('浅色主题深色图标，深色主题浅色图标（Android 与 iOS 两个字段）', () {
    final light = StatusBarArea.styleFor(Brightness.light);
    expect(light.statusBarIconBrightness, Brightness.dark);
    expect(light.statusBarBrightness, Brightness.light);
    final dark = StatusBarArea.styleFor(Brightness.dark);
    expect(dark.statusBarIconBrightness, Brightness.light);
    expect(dark.statusBarBrightness, Brightness.dark);
  });

  for (final entry in {'我的': const ProfilePageV2(), '养生': const WellnessHomePage()}.entries) {
    testWidgets('「${entry.key}」页设置状态栏样式，滚动内容在状态栏下面（问题 44）', (tester) async {
      await _pump(tester, entry.value, Brightness.light);
      final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find.byWidgetPredicate((w) => w is AnnotatedRegion<SystemUiOverlayStyle>),
      );
      expect(region.value.statusBarIconBrightness, Brightness.dark);
      final scroll = tester.getRect(find.byType(Scrollable).first);
      expect(scroll.top, greaterThanOrEqualTo(32), reason: '滚动区域不能伸进状态栏');
    });
  }

  testWidgets('登录页滚动时品牌标志留在状态栏下面', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = FakeViewPadding.zero;
    tester.view.viewPadding = const FakeViewPadding(top: 32);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: LoginPage()));
    await tester.pump();
    final logo = tester.getRect(find.byType(Image).first);
    expect(logo.top, greaterThanOrEqualTo(32), reason: '登录页标志不能钻进状态栏');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -240));
    await tester.pump();
    final scrolled = tester.getRect(find.byType(Scrollable).first);
    expect(scrolled.top, greaterThanOrEqualTo(32), reason: '登录页滚动区域不能伸进状态栏');
  });

  testWidgets('养生文库页浅色背景使用深色状态栏图标', (tester) async {
    SharedPreferences.setMockInitialValues({'auth_token': 'local-test'});
    await StorageManager.init();
    final dio = Dio(BaseOptions(baseUrl: 'https://local.test'));
    dio.httpClientAdapter = _LibraryAdapter();
    await _pump(tester, WellnessLibraryPage(client: dio), Brightness.light);
    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.byWidgetPredicate((w) => w is AnnotatedRegion<SystemUiOverlayStyle>),
    );
    expect(region.value.statusBarIconBrightness, Brightness.dark);
    expect(region.value.statusBarBrightness, Brightness.light);
  });
}

class _LibraryAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    return ResponseBody.fromString(
      '{"success":true,"data":{"items":[{"id":"c1","title":"热粥","description":"晚饭喝一碗热粥","type":"food","category":"饮食","review_status":"待审核"}],"total":1}}',
      200,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
    );
  }

  @override
  void close({bool force = false}) {}
}

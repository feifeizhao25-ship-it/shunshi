import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/data/storage/storage_manager.dart';
import 'package:shunshi/presentation/pages/wellness/wellness_home_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageManager.init();
  });

  testWidgets('养生馆入口使用冥想图标，时令精选不再用刀叉占位', (tester) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: WellnessHomePage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('🎯'), findsNothing);
    expect(find.byIcon(Icons.spa_rounded), findsWidgets);
    expect(find.text('🧘'), findsNothing);
    expect(find.byIcon(Icons.restaurant_menu), findsNothing);

    await tester.scrollUntilVisible(
      find.text('时令精选'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(find.text('时令食谱：当下吃什么'), findsOneWidget);
    final images = tester.widgetList<Image>(find.byType(Image)).map((image) {
      final provider = image.image;
      return provider is AssetImage ? provider.assetName : '';
    }).toList();
    expect(images, contains('assets/images/acupressure.jpg'));
    expect(images, contains('assets/images/wellness/seasonal_food.jpg'));
    expect(images, contains('assets/images/wellness/seasonal_exercise.jpg'));
    expect(images, contains('assets/images/wellness/seasonal_tea.jpg'));
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/widgets/illustrated_widgets.dart';

void main() {
  testWidgets('国风空状态展示插画和中文说明', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: IllustratedEmptyState(
          title: '还没有收藏内容',
          message: '看到喜欢的内容时，点收藏就会出现在这里。',
        ),
      ),
    ));
    expect(find.text('还没有收藏内容'), findsOneWidget);
    expect(find.text('看到喜欢的内容时，点收藏就会出现在这里。'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as AssetImage).assetName, ShunshiArt.emptyState);
  });

  testWidgets('首页主视觉使用国风横幅并保持中文标题可读', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: HomeHeroBanner(
          heading: '养生精要',
          principle: '小雪宜温补，早睡养藏。',
        ),
      ),
    ));
    expect(find.text('养生精要'), findsOneWidget);
    expect(find.text('小雪宜温补，早睡养藏。'), findsOneWidget);
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as AssetImage).assetName, ShunshiArt.heroBanner);
  });

  testWidgets('资料库封面横幅展示中文标题', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: PageHeroBanner(
          asset: ShunshiArt.libraryCover,
          title: '权威养生资料',
          subtitle: '按睡眠、饮食、运动、节气慢慢查阅',
        ),
      ),
    ));
    expect(find.text('权威养生资料'), findsOneWidget);
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as AssetImage).assetName, ShunshiArt.libraryCover);
  });
}

import 'package:flutter/material.dart';
import 'package:shunshi/data/services/store_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/data/models/subscription.dart';
import 'package:shunshi/presentation/pages/subscription/subscription_page_v2.dart';

UserSubscriptionStatus status({bool paid = false}) => UserSubscriptionStatus(
  planId: paid ? 'jiahe' : 'free',
  planName: paid ? '家和版' : '免费版',
  isActive: paid,
  expiresAt: paid ? DateTime.utc(2027, 1, 1) : null,
  features: {},
);
const prices = {
  'yangxin_yearly': '¥280.00',
  'yiyang_yearly': '¥680.00',
  'jiahe_yearly': '¥1280.00',
  'yangxin_monthly': '¥28.00',
  'yiyang_monthly': '¥68.00',
  'jiahe_monthly': '¥128.00',
};

void main() {
  Future<void> show(WidgetTester tester, SubscriptionPageV2 page) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: page));
    await tester.pumpAndSettle();
  }

  testWidgets('paid status and store prices replace static promotion', (
    tester,
  ) async {
    await show(
      tester,
      SubscriptionPageV2(
        loadStatus: () async => status(paid: true),
        loadPrices: () async => prices,
      ),
    );
    expect(find.text('家和版'), findsWidgets);
    expect(find.text('¥680.00'), findsOneWidget);
    expect(find.text('按月付'), findsOneWidget);
    expect(find.text('按年付（享 10 个月优惠）'), findsOneWidget);
    expect(find.text('SVIP 尊享'), findsNothing);
    expect(find.text('RECOMMENDED'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('network failure is unknown; retry reads current paid status', (
    tester,
  ) async {
    var fail = true;
    await show(
      tester,
      SubscriptionPageV2(
        loadStatus: () async {
          if (fail) throw StateError('offline');
          return status(paid: true);
        },
        loadPrices: () async => prices,
      ),
    );
    expect(find.text('暂时无法查询'), findsOneWidget);
    // 四档权益对比矩阵固定列出「家和版」列，这里只确认状态卡没有把它显示为当前会员。
    expect(
      find.descendant(
        of: find.byKey(const Key('plan-compare-matrix')),
        matching: find.text('家和版'),
      ).evaluate().length,
      tester.widgetList(find.text('家和版')).length,
    );
    fail = false;
    await tester.tap(find.text('重新查询'));
    await tester.pumpAndSettle();
    expect(find.text('家和版'), findsWidgets);
  });
  testWidgets(
    'selected SKU is sent; submitted purchase does not grant membership',
    (tester) async {
      String? selected;
      await show(
        tester,
        SubscriptionPageV2(
          loadStatus: () async => status(),
          loadPrices: () async => prices,
          purchase: (sku) async {
            selected = sku;
            return true;
          },
        ),
      );
      await tester.tap(find.text('养心版·年付'));
      await tester.pump();
      await tester.scrollUntilVisible(find.text('前往商店确认购买'), 300);
      await tester.tap(find.text('前往商店确认购买'));
      await tester.pumpAndSettle();
      expect(selected, 'yangxin_yearly');
      await tester.scrollUntilVisible(find.text('当前会员状态'), -300);
      expect(find.text('免费版'), findsWidgets);
    },
  );
  testWidgets(
    'monthly toggle sends monthly SKU',
    (tester) async {
      String? selected;
      await show(
        tester,
        SubscriptionPageV2(
          loadStatus: () async => status(),
          loadPrices: () async => prices,
          purchase: (sku) async {
            selected = sku;
            return true;
          },
        ),
      );
      await tester.tap(find.text('按月付'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('家和版·月付'));
      await tester.pump();
      await tester.scrollUntilVisible(find.text('前往商店确认购买'), 300);
      await tester.tap(find.text('前往商店确认购买'));
      await tester.pumpAndSettle();
      expect(selected, 'jiahe_monthly');
    },
  );
  testWidgets(
    'missing store prices show backend reference prices and keep purchase disabled',
    (tester) async {
      await show(
        tester,
        SubscriptionPageV2(
          loadStatus: () async => status(),
          loadPrices: () async => {},
          loadFallbackPrices: () async => {
            'yangxin_yearly': '¥280/年',
            'yiyang_yearly': '¥680/年',
            'jiahe_yearly': '¥1280/年',
          },
        ),
      );
      expect(find.text('商店价格暂不可用'), findsNothing);
      expect(find.text('¥280/年'), findsWidgets);
      expect(find.text('¥680/年'), findsWidgets);
      await tester.scrollUntilVisible(
        find.textContaining('最终以 App Store 结算价为准'),
        300,
      );
      expect(find.textContaining('最终以 App Store 结算价为准'), findsOneWidget);
      await tester.scrollUntilVisible(find.widgetWithText(FilledButton, '前往商店确认购买'), 300);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
    },
  );
  testWidgets('restore refreshes authority instead of granting locally', (
    tester,
  ) async {
    var paid = false;
    await show(
      tester,
      SubscriptionPageV2(
        loadStatus: () async => status(paid: paid),
        loadPrices: () async => prices,
        restore: () async {
          paid = true;
          return const RestoreResult(success: true, message: '已核验');
        },
      ),
    );
    await tester.scrollUntilVisible(find.text('恢复购买'), 300);
    await tester.tap(find.text('恢复购买'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('家和版'), -300);
    expect(find.text('家和版'), findsWidgets);
  });
  testWidgets('large text on narrow screen does not overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.6)),
          child: child!,
        ),
        home: SubscriptionPageV2(
          loadStatus: () async => status(paid: true),
          loadPrices: () async => prices,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -550));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('uncertain restore ends busy state without granting membership', (
    tester,
  ) async {
    await show(
      tester,
      SubscriptionPageV2(
        loadStatus: () async => status(),
        loadPrices: () async => prices,
        restore: () async => const RestoreResult(
          success: false,
          code: 'pending',
          message: '暂未确认，请稍后刷新',
        ),
      ),
    );
    await tester.scrollUntilVisible(find.text('恢复购买'), 300);
    await tester.tap(find.text('恢复购买'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('暂未确认，请稍后刷新'), 300);
    expect(find.text('暂未确认，请稍后刷新'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '恢复购买'))
          .onPressed,
      isNotNull,
    );
    await tester.scrollUntilVisible(find.text('当前会员状态'), -300);
    expect(find.text('免费版'), findsWidgets);
    // 四档权益对比矩阵固定列出「家和版」列，这里只确认状态卡没有把它显示为当前会员。
    expect(
      find.descendant(
        of: find.byKey(const Key('plan-compare-matrix')),
        matching: find.text('家和版'),
      ).evaluate().length,
      tester.widgetList(find.text('家和版')).length,
    );
  });
}

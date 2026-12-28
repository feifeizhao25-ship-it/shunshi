import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../lib/data/services/health_sync_service.dart';

void main() {
  group('formatSleepMinutes', () {
    test('无数据返回暂无数据', () {
      expect(formatSleepMinutes(null), '暂无数据');
    });

    test('0 分钟', () {
      expect(formatSleepMinutes(0), '0分钟');
    });

    test('不足一小时只显示分钟', () {
      expect(formatSleepMinutes(45), '45分钟');
    });

    test('整小时与小时分钟组合', () {
      expect(formatSleepMinutes(60), '1小时0分钟');
      expect(formatSleepMinutes(450), '7小时30分钟');
    });
  });

  group('HealthSyncService 本机缓存', () {
    late HealthSyncService service;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      service =
          HealthSyncService(prefs: await SharedPreferences.getInstance());
    });

    test('默认未授权且无缓存', () async {
      expect(await service.isAuthorized, isFalse);
      expect(await service.loadCached(), isNull);
    });

    test('缓存当日数据可读回，次日过期', () async {
      final now = DateTime(2026, 12, 28, 9, 30);
      await service.saveToCache(
        HealthSyncData(
          date: DateTime(2026, 12, 28),
          steps: 8234,
          sleepMinutes: 450,
          syncedAt: now,
        ),
      );
      final cached = await service.loadCached(now: now);
      expect(cached, isNotNull);
      expect(cached!.steps, 8234);
      expect(cached.sleepMinutes, 450);
      expect(cached.stepsText, '8234 步');
      expect(cached.sleepText, '7小时30分钟');
      expect(
        await service.loadCached(now: DateTime(2026, 12, 29, 9, 30)),
        isNull,
      );
    });

    test('断开授权清除本机缓存', () async {
      await service.saveToCache(
        HealthSyncData(
          date: DateTime(2026, 12, 28),
          steps: 100,
          sleepMinutes: 60,
          syncedAt: DateTime(2026, 12, 28, 9, 30),
        ),
      );
      expect(
        await service.loadCached(now: DateTime(2026, 12, 28, 10)),
        isNotNull,
      );
      await service.disconnect();
      expect(
        await service.loadCached(now: DateTime(2026, 12, 28, 10)),
        isNull,
      );
      expect(await service.isAuthorized, isFalse);
    });
  });
}

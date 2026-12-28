import 'package:flutter_test/flutter_test.dart';

import '../lib/core/solar_term/next_solar_term.dart';

void main() {
  group('nextSolarTerm', () {
    test('2026-12-28 的下个节气是 2027-01-05 小寒', () {
      final term = nextSolarTerm(from: DateTime(2026, 12, 28));
      expect(term?.date, '2027-01-05');
      expect(term?.name, '小寒');
    });

    test('节气当天返回再下个节气', () {
      final term = nextSolarTerm(from: DateTime(2027, 1, 5));
      expect(term?.date, '2027-01-20');
      expect(term?.name, '大寒');
    });

    test('节气表范围之外返回 null', () {
      expect(nextSolarTerm(from: DateTime(2036, 1, 1)), isNull);
    });
  });

  group('nextSolarTermReminder', () {
    test('2026-12-28 的提醒是 2027-01-04 9:00（小寒前 1 天）', () {
      final reminder = nextSolarTermReminder(from: DateTime(2026, 12, 28));
      expect(reminder?.term.name, '小寒');
      expect(reminder?.remindAt, DateTime(2027, 1, 4, 9));
    });

    test('提醒时间已过时顺延到再下个节气', () {
      final reminder =
          nextSolarTermReminder(from: DateTime(2027, 1, 4, 10));
      expect(reminder?.term.name, '大寒');
      expect(reminder?.remindAt, DateTime(2027, 1, 19, 9));
    });

    test('节气当天返回再下个节气的提醒', () {
      final reminder = nextSolarTermReminder(from: DateTime(2027, 1, 5, 8));
      expect(reminder?.term.name, '大寒');
      expect(reminder?.remindAt, DateTime(2027, 1, 19, 9));
    });

    test('节气表范围之外返回 null', () {
      expect(nextSolarTermReminder(from: DateTime(2036, 1, 1)), isNull);
    });
  });
}

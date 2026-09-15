import 'package:contador/domain/models/money.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MonthKey', () {
    test('of formats the month with two digits', () {
      expect(MonthKey.of(DateTime(2026, 3, 15)), '2026-03');
    });

    test('next crosses the year boundary', () {
      expect(MonthKey.next('2026-12'), '2027-01');
    });

    test('previous crosses the year boundary', () {
      expect(MonthKey.previous('2026-01'), '2025-12');
    });

    test('lastDay handles February in a leap year', () {
      expect(MonthKey.lastDay('2028-02'), DateTime(2028, 2, 29));
    });

    test('endExclusive is the first day of the next month', () {
      expect(MonthKey.endExclusive('2026-09'), DateTime(2026, 10));
    });
  });

  group('Money', () {
    test('round removes floating point noise', () {
      expect(Money.round(0.1 + 0.2), 0.3);
    });

    test('isZero tolerates sub-cent values', () {
      expect(Money.isZero(0.004), isTrue);
      expect(Money.isZero(-0.01), isFalse);
    });
  });
}

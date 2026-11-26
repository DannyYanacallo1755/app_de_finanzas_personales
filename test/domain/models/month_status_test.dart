import 'package:contador/domain/models/month_status.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 26);

  MonthlyBudget budget(String key, {bool closed = false}) =>
      MonthlyBudget(monthKey: key, totalBudget: 0, closed: closed);

  test('a future month is future', () {
    expect(monthStatusOf('2026-12', null, now), MonthStatus.future);
    expect(
      monthStatusOf('2027-01', budget('2027-01'), now),
      MonthStatus.future,
    );
  });

  test('the current month is current even with a budget', () {
    expect(
      monthStatusOf('2026-11', budget('2026-11'), now),
      MonthStatus.current,
    );
    expect(monthStatusOf('2026-11', null, now), MonthStatus.current);
  });

  test('a closed past month is closed', () {
    expect(
      monthStatusOf('2026-10', budget('2026-10', closed: true), now),
      MonthStatus.closed,
    );
  });

  test('a past month with an open budget is openPast', () {
    expect(
      monthStatusOf('2026-10', budget('2026-10'), now),
      MonthStatus.openPast,
    );
  });

  test('a past month without budget is empty', () {
    expect(monthStatusOf('2025-03', null, now), MonthStatus.empty);
  });
}

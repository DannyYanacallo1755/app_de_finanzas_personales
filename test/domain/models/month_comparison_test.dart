import 'package:contador/domain/models/month_comparison.dart';
import 'package:contador/domain/models/month_summary.dart';
import 'package:flutter_test/flutter_test.dart';

MonthSummary _summary(String key,
        {double income = 0, Map<String, double> spent = const {}}) =>
    MonthSummary(
      monthKey: key,
      carryOver: 0,
      baseIncome: income,
      additionalIncome: 0,
      totalBudget: 0,
      totalSpent: spent.values.fold(0.0, (s, v) => s + v),
      spentByCategory: spent,
      spentByMethod: const {},
      expenseCount: spent.length,
    );

void main() {
  test('categoryChanges is sorted by absolute difference', () {
    final comparison = MonthComparison([
      _summary('2026-08', spent: {'food': 100, 'home': 500, 'leisure': 40}),
      _summary('2026-09', spent: {'food': 150, 'home': 300, 'health': 80}),
    ]);

    final changes = comparison.categoryChanges;

    expect(changes.map((c) => c.categoryId),
        ['home', 'health', 'food', 'leisure']);
    expect(changes.first.percent, -40);
    expect(changes[1].percent, isNull);
    expect(changes[2].difference, 50);
  });

  test('averageSpent and maxAmount cover all months', () {
    final comparison = MonthComparison([
      _summary('2026-08', income: 1000, spent: {'food': 100}),
      _summary('2026-09', spent: {'food': 300}),
    ]);

    expect(comparison.averageSpent, 200);
    expect(comparison.maxAmount, 1000);
  });

  test('a single month has no previous month nor changes', () {
    final comparison = MonthComparison([_summary('2026-09')]);

    expect(comparison.previous, isNull);
    expect(comparison.categoryChanges, isEmpty);
  });
}

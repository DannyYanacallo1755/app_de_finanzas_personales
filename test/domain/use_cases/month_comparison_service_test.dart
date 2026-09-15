import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/use_cases/month_comparison_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/in_memory_repositories.dart';

Expense _expense(double amount, DateTime date) => Expense(
      id: '',
      amount: amount,
      categoryId: 'food',
      description: '',
      date: date,
    );

void main() {
  late InMemoryBudgetRepository budgets;
  late InMemoryExpenseRepository expenses;
  late MonthComparisonService service;

  setUp(() {
    budgets = InMemoryBudgetRepository();
    expenses = InMemoryExpenseRepository();
    service = MonthComparisonService(budgets: budgets, expenses: expenses);
  });

  List<String> keys(comparison) =>
      [for (final month in comparison.months) month.monthKey as String];

  test('orders months and drops leading months without data', () async {
    budgets.budgets['2026-08'] =
        MonthlyBudget(monthKey: '2026-08', income: 1000, totalBudget: 0);
    await expenses.add(_expense(300, DateTime(2026, 8, 3)));
    await expenses.add(_expense(100, DateTime(2026, 9, 3)));

    final comparison = await service.lastMonths('2026-09');

    expect(keys(comparison), ['2026-08', '2026-09']);
    expect(comparison.current.totalSpent, 100);
  });

  test('keeps empty months in the middle', () async {
    await expenses.add(_expense(50, DateTime(2026, 7, 3)));
    await expenses.add(_expense(60, DateTime(2026, 9, 3)));

    final comparison = await service.lastMonths('2026-09');

    expect(keys(comparison), ['2026-07', '2026-08', '2026-09']);
  });

  test('returns only the requested month when there is no data', () async {
    final comparison = await service.lastMonths('2026-09');

    expect(keys(comparison), ['2026-09']);
  });

  test('limits the number of months', () async {
    await expenses.add(_expense(10, DateTime(2026, 1, 3)));
    await expenses.add(_expense(20, DateTime(2026, 7, 3)));

    final comparison = await service.lastMonths('2026-09', count: 3);

    expect(keys(comparison), ['2026-07', '2026-08', '2026-09']);
  });
}

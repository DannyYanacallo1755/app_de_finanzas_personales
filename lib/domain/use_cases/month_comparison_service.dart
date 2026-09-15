import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/month_comparison.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/month_summary.dart';

class MonthComparisonService {
  MonthComparisonService({
    required BudgetRepository budgets,
    required ExpenseRepository expenses,
  })  : _budgets = budgets,
        _expenses = expenses;

  final BudgetRepository _budgets;
  final ExpenseRepository _expenses;

  /// Hasta [count] meses que terminan en [untilMonthKey]. Descarta los meses
  /// iniciales sin ningún dato (anteriores a empezar a usar la app).
  Future<MonthComparison> lastMonths(String untilMonthKey,
      {int count = 6}) async {
    final keys = [untilMonthKey];
    while (keys.length < count) {
      keys.insert(0, MonthKey.previous(keys.first));
    }
    final summaries = await Future.wait(keys.map((key) async =>
        MonthSummary.from(
          monthKey: key,
          budget: await _budgets.getBudget(key),
          expenses: await _expenses.getMonth(key),
        )));
    final firstWithData = summaries.indexWhere(
        (s) => s.totalIncome > 0 || s.totalSpent > 0 || s.carryOver != 0);
    if (firstWithData < 0) return MonthComparison([summaries.last]);
    return MonthComparison(summaries.sublist(firstWithData));
  }
}

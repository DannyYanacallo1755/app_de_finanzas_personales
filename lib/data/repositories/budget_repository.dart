import 'package:contador/domain/models/monthly_budget.dart';

abstract class BudgetRepository {
  Future<MonthlyBudget?> getBudget(String monthKey);

  Future<void> saveBudget(MonthlyBudget budget);

  /// Todos los meses configurados, del más antiguo al más reciente.
  Future<List<MonthlyBudget>> getAllBudgets();
}

import 'package:contador/domain/models/monthly_budget.dart';

/// Las escrituras terminan en cuanto quedan en cola localmente; no esperan la
/// confirmación del servidor (las lecturas ya incluyen lo pendiente).
abstract class BudgetRepository {
  Future<MonthlyBudget?> getBudget(String monthKey);

  /// Returns once the write is queued locally; server acknowledgement is not
  /// awaited.
  Future<void> saveBudget(MonthlyBudget budget);

  /// Saves all budgets atomically (todos o ninguno).
  /// Returns once the write is queued locally; server acknowledgement is not
  /// awaited.
  Future<void> saveBudgets(List<MonthlyBudget> budgets);

  /// Todos los meses configurados, del más antiguo al más reciente.
  Future<List<MonthlyBudget>> getAllBudgets();
}

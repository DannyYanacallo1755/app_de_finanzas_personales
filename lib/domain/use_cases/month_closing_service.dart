import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/money.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/month_summary.dart';
import 'package:contador/domain/models/monthly_budget.dart';

/// Cierre de mes y traspaso del saldo al mes siguiente.
class MonthClosingService {
  MonthClosingService({
    required BudgetRepository budgets,
    required ExpenseRepository expenses,
    DateTime Function()? clock,
  }) : _budgets = budgets,
       _expenses = expenses,
       _clock = clock ?? DateTime.now;

  final BudgetRepository _budgets;
  final ExpenseRepository _expenses;
  final DateTime Function() _clock;

  /// Mes configurado más antiguo, anterior a [currentMonthKey], que sigue
  /// abierto y cuyo cierre no se descartó.
  Future<String?> oldestUnclosedMonthBefore(String currentMonthKey) async {
    final all = await _budgets.getAllBudgets();
    for (final budget in all) {
      if (budget.monthKey.compareTo(currentMonthKey) < 0 &&
          !budget.closed &&
          !budget.closeDismissed) {
        return budget.monthKey;
      }
    }
    return null;
  }

  /// Deja [monthKey] abierto sin volver a proponer su cierre. Su saldo no
  /// pasa a ningún mes hasta que se cierre a mano.
  Future<void> dismissClose(String monthKey) async {
    final budget =
        await _budgets.getBudget(monthKey) ??
        MonthlyBudget(monthKey: monthKey, totalBudget: 0);
    await _budgets.saveBudget(budget.copyWith(closeDismissed: true));
  }

  Future<MonthSummary> summaryFor(String monthKey) async {
    final budget = await _budgets.getBudget(monthKey);
    final expenses = await _expenses.getMonth(monthKey);
    return MonthSummary.from(
      monthKey: monthKey,
      budget: budget,
      expenses: expenses,
    );
  }

  /// Cierra [monthKey] y deja su saldo (positivo o negativo) como saldo
  /// arrastrado del mes siguiente. Si el mes siguiente no existe, lo crea
  /// copiando la configuración ([copyConfig]) o vacío. Si ya existe, conserva
  /// su configuración.
  Future<MonthSummary> closeMonth(
    String monthKey, {
    required bool copyConfig,
  }) async {
    final budget =
        await _budgets.getBudget(monthKey) ??
        MonthlyBudget(monthKey: monthKey, totalBudget: 0);
    final summary = await summaryFor(monthKey);
    final closed = budget.copyWith(
      closed: true,
      closedAt: _clock(),
      closingBalance: summary.balance,
    );

    final nextKey = MonthKey.next(monthKey);
    final stored = await _budgets.getBudget(nextKey);
    final MonthlyBudget next;
    if (stored == null) {
      next = copyConfig
          ? budget.asTemplateFor(nextKey)
          : MonthlyBudget(monthKey: nextKey, totalBudget: 0);
    } else if (copyConfig && stored.isUnconfigured) {
      // El mes siguiente solo tenía movimientos (un abono, un ingreso
      // extra…): recibe la configuración y los conserva.
      next = budget
          .asTemplateFor(nextKey)
          .copyWith(
            additionalIncomes: stored.additionalIncomes,
            transfers: stored.transfers,
            debtMovements: stored.debtMovements,
            closeDismissed: stored.closeDismissed,
          );
    } else {
      next = stored;
    }
    final updatedNext = next.copyWith(
      carryOver: summary.balance,
      carryOverFrom: monthKey,
    );

    // Ambos meses en una sola escritura: nunca queda un mes cerrado sin su
    // saldo traspasado (ni al revés).
    await _budgets.saveBudgets([closed, updatedNext]);
    await propagateFrom(nextKey);
    return summary;
  }

  /// Recalcula los saldos cuando cambia algo de [monthKey] ya cerrado
  /// (p. ej. se editó un gasto antiguo), en cadena hacia los meses siguientes.
  Future<void> propagateFrom(String monthKey) async {
    var key = monthKey;
    while (true) {
      final budget = await _budgets.getBudget(key);
      if (budget == null || !budget.closed) return;

      final summary = await summaryFor(key);
      final previousBalance = budget.closingBalance;
      if (previousBalance == null ||
          !Money.isZero(previousBalance - summary.balance)) {
        await _budgets.saveBudget(
          budget.copyWith(closingBalance: summary.balance),
        );
      }

      final nextKey = MonthKey.next(key);
      final next = await _budgets.getBudget(nextKey);
      if (next == null || next.carryOverFrom != key) return;
      if (Money.isZero(next.carryOver - summary.balance)) return;
      await _budgets.saveBudget(next.copyWith(carryOver: summary.balance));
      key = nextKey;
    }
  }
}

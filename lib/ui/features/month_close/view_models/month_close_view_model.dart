import 'dart:async';

import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/additional_income.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/month_summary.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:flutter/foundation.dart';

/// Estado del resumen de cierre de un mes.
class MonthCloseViewModel extends ChangeNotifier {
  MonthCloseViewModel({
    required this.monthKey,
    required BudgetRepository budgets,
    required ExpenseRepository expenses,
    required RecurringExpenseRepository recurring,
    required AppProvider app,
    DateTime Function()? clock,
  }) : _budgets = budgets,
       _expenses = expenses,
       _recurring = recurring,
       _app = app,
       _clock = clock ?? DateTime.now;

  final String monthKey;
  final BudgetRepository _budgets;
  final ExpenseRepository _expenses;
  final RecurringExpenseRepository _recurring;
  final AppProvider _app;
  final DateTime Function() _clock;

  MonthlyBudget? _budget;
  List<Expense> _monthExpenses = const [];
  StreamSubscription<List<Expense>>? _sub;
  bool _loading = true;
  bool _closing = false;
  bool _copyConfig = true;
  bool _nextMonthExists = false;
  List<RecurringExpense> _upcomingRecurring = const [];
  String? _error;
  bool _disposed = false;

  String get nextMonthKey => MonthKey.next(monthKey);
  bool get loading => _loading;
  bool get closing => _closing;
  bool get copyConfig => _copyConfig;
  String? get error => _error;
  bool get alreadyClosed => _budget?.closed ?? false;

  /// Gastos esperados del mes siguiente aún sin registrar ni omitir. Nada se
  /// registra solo: se confirmarán desde "Por pagar".
  List<RecurringExpense> get upcomingRecurring => _upcomingRecurring;

  /// Solo se pregunta qué configuración usar si el mes siguiente no existe.
  bool get asksForConfig => !alreadyClosed && !_nextMonthExists;

  List<AdditionalIncome> get additionalIncomes =>
      _budget?.additionalIncomes ?? const [];

  MonthSummary get summary => MonthSummary.from(
    monthKey: monthKey,
    budget: _budget,
    expenses: _monthExpenses,
  );

  static const _loadError = 'No se pudo cargar el resumen. Revisa tu conexión.';

  Future<void> load() async {
    try {
      _nextMonthExists = await _budgets.getBudget(nextMonthKey) != null;
      // Solo se anuncian si el mes siguiente es el actual o uno futuro, y
      // sin los que ya se registraron u omitieron en ese mes.
      final showUpcoming = nextMonthKey.compareTo(MonthKey.of(_clock())) >= 0;
      _upcomingRecurring = showUpcoming
          ? (await _recurring.getAll())
                .where(
                  (item) =>
                      item.appliesTo(nextMonthKey) &&
                      !item.isGeneratedFor(nextMonthKey),
                )
                .toList()
          : const [];
      await _reloadBudget();
    } catch (e) {
      debugPrint('No se pudo cargar el cierre de $monthKey: $e');
      _failLoad();
      return;
    }
    if (_disposed) return;
    _sub = _expenses
        .watchMonth(monthKey)
        .listen(
          (list) {
            _monthExpenses = list;
            _loading = false;
            _notify();
          },
          onError: (Object e) {
            debugPrint('No se pudieron leer los gastos de $monthKey: $e');
            _failLoad();
          },
        );
  }

  void _failLoad() {
    _loading = false;
    _error = _loadError;
    _notify();
  }

  void setCopyConfig(bool value) {
    _copyConfig = value;
    _notify();
  }

  Future<void> addIncome(String label, double amount) async {
    await _app.addAdditionalIncome(
      monthKey,
      AdditionalIncome(label: label, amount: amount),
    );
    await _reloadBudget();
  }

  /// Cierra el mes. Devuelve `false` si falló; el motivo queda en [error].
  Future<bool> confirmClose() async {
    if (alreadyClosed) return true;
    _closing = true;
    _error = null;
    _notify();
    try {
      await _app.closeMonth(monthKey, copyConfig: _copyConfig);
      return true;
    } catch (_) {
      _error =
          'No se pudo cerrar el mes. Revisa tu conexión e inténtalo de nuevo.';
      return false;
    } finally {
      _closing = false;
      _notify();
    }
  }

  /// Deja el mes abierto sin volver a proponer su cierre. Devuelve `false`
  /// si falló; el motivo queda en [error].
  Future<bool> dismiss() async {
    _closing = true;
    _error = null;
    _notify();
    try {
      await _app.dismissMonthClose(monthKey);
      return true;
    } catch (_) {
      _error = 'No se pudo guardar. Revisa tu conexión e inténtalo de nuevo.';
      return false;
    } finally {
      _closing = false;
      _notify();
    }
  }

  Future<void> _reloadBudget() async {
    _budget = await _budgets.getBudget(monthKey);
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}

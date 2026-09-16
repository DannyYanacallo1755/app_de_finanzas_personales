import 'dart:async';

import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/additional_income.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/money_transfer.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/month_summary.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/use_cases/expected_expense_service.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:flutter/foundation.dart';

class AppProvider extends ChangeNotifier {
  AppProvider({
    required BudgetRepository budgets,
    required ExpenseRepository expenses,
    required MonthClosingService closing,
    ExpectedExpenseService? expected,
    DateTime Function()? clock,
  }) : _budgets = budgets,
       _expensesRepo = expenses,
       _closing = closing,
       _expected = expected,
       _clock = clock ?? DateTime.now {
    final now = _clock();
    _selectedMonth = DateTime(now.year, now.month);
  }

  final BudgetRepository _budgets;
  final ExpenseRepository _expensesRepo;
  final MonthClosingService _closing;
  final ExpectedExpenseService? _expected;
  final DateTime Function() _clock;

  late DateTime _selectedMonth;
  MonthlyBudget? _budget;
  List<Expense> _expenses = [];
  bool _loading = true;
  StreamSubscription<List<Expense>>? _expensesSub;
  int _loadGeneration = 0;
  String? _pendingCloseMonthKey;
  List<ExpectedItem> _expectedItems = const [];
  bool _disposed = false;

  DateTime get selectedMonth => _selectedMonth;
  MonthlyBudget? get budget => _budget;
  List<Expense> get expenses => _expenses;
  bool get loading => _loading;

  String get monthKey => MonthKey.of(_selectedMonth);

  /// Mes anterior más antiguo que sigue sin cerrar, o `null`.
  String? get pendingCloseMonthKey => _pendingCloseMonthKey;

  /// Fecha y hora actuales según el reloj del provider.
  DateTime get today => _clock();

  bool get isCurrentMonth => monthKey == MonthKey.of(_clock());

  bool get isSelectedMonthClosed => _budget?.closed ?? false;

  /// Quincena en curso (1 o 2). Solo existe cuando se ve el mes actual.
  int? get activeFortnight {
    if (!isCurrentMonth) return null;
    return _clock().day <= 15 ? 1 : 2;
  }

  // ─── Saldo ────────────────────────────────────────────────────────────────

  MonthSummary get summary => MonthSummary.from(
    monthKey: monthKey,
    budget: _budget,
    expenses: _expenses,
  );

  double get carryOver => _budget?.carryOver ?? 0.0;

  /// Saldo anterior + ingresos del mes.
  double get available => summary.available;

  /// Saldo anterior + ingresos − gastado. Es lo que pasa al mes siguiente.
  double get balance => summary.balance;

  double spentByMethod(PaymentMethod method) =>
      summary.spentByMethod[method] ?? 0.0;

  /// Lo que queda en efectivo o en banco: lo que entró (ingreso base
  /// repartido, ingresos extra con método y movimientos) menos lo gastado
  /// con ese método.
  double remainingByMethod(PaymentMethod method) =>
      availableByMethod(method) - spentByMethod(method);

  double availableByMethod(PaymentMethod method) =>
      _budget?.availableByMethod(method) ?? 0.0;

  /// Hay algo que mostrar por separado en efectivo y banco.
  bool get hasMethodBreakdown => _budget?.hasMethodBreakdown ?? false;

  List<MoneyTransfer> get transfers => _budget?.transfers ?? const [];

  /// Gastos esperados del mes actual (y los del anterior aún sin pagar) sin
  /// confirmar ni omitir, ordenados por fecha.
  List<ExpectedItem> get expectedItems =>
      isCurrentMonth ? _expectedItems : const [];

  /// Gastos esperados cuyo día ya llegó: esperan confirmación.
  List<ExpectedItem> get dueExpected =>
      expectedItems.where((entry) => entry.isDue).toList();

  /// Lo que falta por pagar de los gastos esperados (descontando pagos
  /// parciales).
  double get expectedPendingTotal =>
      expectedItems.fold(0.0, (sum, entry) => sum + entry.remaining);

  // ─── Income ───────────────────────────────────────────────────────────────

  double get income => _budget?.income ?? 0.0;
  double get incomeCash => _budget?.incomeCash ?? 0.0;
  double get incomeBank => _budget?.incomeBank ?? 0.0;
  bool get splitIncome => _budget?.splitIncome ?? false;

  List<AdditionalIncome> get additionalIncomes =>
      _budget?.additionalIncomes ?? [];

  double get totalAdditionalIncome =>
      additionalIncomes.fold(0.0, (s, e) => s + e.amount);
  double get totalIncome => income + totalAdditionalIncome;

  // ─── Totals ──────────────────────────────────────────────────────────────

  double get totalSpent => _expenses.fold(0.0, (sum, e) => sum + e.amount);

  double get totalBudget => _budget?.totalBudget ?? 0.0;

  /// Positivo = queda presupuesto. Negativo = pasado de presupuesto.
  double get remaining => totalBudget - totalSpent;

  bool get isOverBudget => remaining < 0;

  double get progressRatio =>
      totalBudget > 0 ? (totalSpent / totalBudget).clamp(0.0, 1.0) : 0.0;

  // ─── Per category ────────────────────────────────────────────────────────

  double spentByCategory(String categoryId) => _expenses
      .where((e) => e.categoryId == categoryId)
      .fold(0.0, (s, e) => s + e.amount);

  double budgetForCategory(String categoryId) =>
      _budget?.categoryBudgets[categoryId] ?? 0.0;

  /// Presupuesto de categoría para una quincena concreta.
  /// Si no hay valores por quincena, reparte el total a la mitad.
  double categoryBudgetF(String categoryId, int fortnight) {
    if (fortnight == 1) {
      final v = _budget?.categoryBudgetsF1[categoryId] ?? 0.0;
      if (v > 0) return v;
    } else {
      final v = _budget?.categoryBudgetsF2[categoryId] ?? 0.0;
      if (v > 0) return v;
    }
    // Fallback: mitad del presupuesto total de la categoría
    return budgetForCategory(categoryId) / 2;
  }

  double remainingForCategory(String categoryId) =>
      budgetForCategory(categoryId) - spentByCategory(categoryId);

  double categoryProgressRatio(String categoryId) {
    final b = budgetForCategory(categoryId);
    if (b <= 0) return 0.0;
    return (spentByCategory(categoryId) / b).clamp(0.0, 1.0);
  }

  // ─── Quincenas ───────────────────────────────────────────────────────────

  bool get splitByFortnight => _budget?.splitByFortnight ?? false;

  double fortnightSpent(int f) => _expenses
      .where((e) => f == 1 ? e.date.day <= 15 : e.date.day > 15)
      .fold(0.0, (s, e) => s + e.amount);

  double spentByCategoryInFortnight(String categoryId, int f) => _expenses
      .where(
        (e) =>
            e.categoryId == categoryId &&
            (f == 1 ? e.date.day <= 15 : e.date.day > 15),
      )
      .fold(0.0, (s, e) => s + e.amount);

  double fortnightBudget(int f) =>
      _budget?.fortnightBudgets[f.toString()] ?? 0.0;

  double fortnightRemaining(int f) => fortnightBudget(f) - fortnightSpent(f);

  double fortnightProgressRatio(int f) {
    final b = fortnightBudget(f);
    if (b <= 0) return 0.0;
    return (fortnightSpent(f) / b).clamp(0.0, 1.0);
  }

  // ─── Init & Load ─────────────────────────────────────────────────────────

  Future<void> init() async {
    await _loadMonth();
    await refreshPendingClose();
    // Los gastos esperados se cargan en segundo plano: la app no espera a la
    // red para mostrarse. Solo se listan; nada se registra solo.
    unawaited(refreshRecurring());
  }

  /// Recarga los gastos esperados del mes actual.
  Future<void> refreshRecurring() async {
    final service = _expected;
    if (service != null) {
      try {
        final now = _clock();
        _expectedItems = await service.pendingFor(MonthKey.of(now), now);
      } catch (e) {
        debugPrint('No se pudieron cargar los gastos esperados: $e');
      }
    }
    // Puede terminar después de cerrar la app.
    if (!_disposed) notifyListeners();
  }

  /// Registra un pago de [amount] para [entry] en su mes. Con [close] el
  /// esperado queda pagado; si no, sigue abierto para más pagos. Solo un
  /// fallo al registrar llega a la UI; recalcular saldos después es
  /// best-effort.
  Future<void> confirmExpected(
    ExpectedItem entry,
    double amount, {
    bool close = true,
  }) async {
    final service = _expected;
    if (service == null) return;
    // Un pago del mes en curso se anota hoy (adelantado o atrasado); uno de
    // un mes anterior conserva su fecha esperada para quedar en ese mes.
    final now = _clock();
    await service.pay(
      entry.item,
      entry.monthKey,
      amount: amount,
      close: close,
      date: entry.monthKey == MonthKey.of(now) ? now : null,
    );
    if (close) {
      _removeExpected(entry);
    } else {
      _updateExpected(entry, paid: entry.paid + amount);
    }
    try {
      await _afterMonthChanged(entry.monthKey);
    } catch (e) {
      debugPrint(
        'No se pudieron recalcular los saldos de '
        '${entry.monthKey}: $e',
      );
    } finally {
      await refreshRecurring();
    }
  }

  /// Cierra [entry] en su mes sin registrar más pagos. No cambia saldos, así
  /// que no hace falta recalcularlos.
  Future<void> skipExpected(ExpectedItem entry) async {
    final service = _expected;
    if (service == null) return;
    await service.skip(entry.item, entry.monthKey);
    _removeExpected(entry);
    await refreshRecurring();
  }

  /// Deshace el cierre de [entry]: vuelve a "Por pagar" con sus pagos.
  Future<void> reopenExpected(ExpectedItem entry) async {
    final service = _expected;
    if (service == null) return;
    await service.reopen(entry.item, entry.monthKey);
    await refreshRecurring();
  }

  /// Quita [entry] de la lista al instante, sin esperar a recargarla.
  void _removeExpected(ExpectedItem entry) {
    _expectedItems = [
      for (final e in _expectedItems)
        if (!_sameEntry(e, entry)) e,
    ];
    if (!_disposed) notifyListeners();
  }

  /// Actualiza lo pagado de [entry] al instante, sin esperar a recargarla.
  void _updateExpected(ExpectedItem entry, {required double paid}) {
    _expectedItems = [
      for (final e in _expectedItems)
        if (_sameEntry(e, entry))
          (
            item: e.item,
            date: e.date,
            isDue: e.isDue,
            monthKey: e.monthKey,
            paid: paid,
          )
        else
          e,
    ];
    if (!_disposed) notifyListeners();
  }

  static bool _sameEntry(ExpectedItem a, ExpectedItem b) =>
      a.item.id == b.item.id && a.monthKey == b.monthKey;

  /// Deja [key] abierto sin volver a proponer su cierre.
  Future<void> dismissMonthClose(String key) async {
    await _closing.dismissClose(key);
    await _reloadBudget();
    await refreshPendingClose();
  }

  Future<void> refreshPendingClose() async {
    try {
      _pendingCloseMonthKey = await _closing.oldestUnclosedMonthBefore(
        MonthKey.of(_clock()),
      );
    } catch (e) {
      debugPrint('No se pudo revisar el cierre pendiente: $e');
    }
    notifyListeners();
  }

  Future<void> _loadMonth() async {
    // Cada carga tiene un número; si mientras tanto empezó otra (cambio
    // rápido de mes), el resultado de la anterior se descarta.
    final generation = ++_loadGeneration;
    final key = monthKey;
    _loading = true;
    _budget = null;
    _expenses = [];
    await _expensesSub?.cancel();
    _expensesSub = null;
    notifyListeners();

    final MonthlyBudget? budget;
    try {
      budget = await _budgets.getBudget(key);
    } catch (e) {
      if (generation != _loadGeneration) return;
      debugPrint('No se pudo cargar el mes $key: $e');
      _loading = false;
      notifyListeners();
      return;
    }
    if (generation != _loadGeneration) return;
    _budget = budget;
    _expensesSub = _expensesRepo
        .watchMonth(key)
        .listen(
          (list) {
            _expenses = list;
            _loading = false;
            notifyListeners();
          },
          onError: (Object _) {
            _loading = false;
            notifyListeners();
          },
        );
  }

  Future<void> changeMonth(DateTime month) async {
    _selectedMonth = DateTime(month.year, month.month);
    await _loadMonth();
  }

  // ─── Budget ───────────────────────────────────────────────────────────────

  /// Guarda la configuración editada conservando el saldo arrastrado y el
  /// estado de cierre del mes.
  Future<void> saveBudgetConfig(MonthlyBudget config) async {
    final key = config.monthKey;
    final stored =
        await _budgets.getBudget(key) ??
        MonthlyBudget(monthKey: key, totalBudget: 0);
    await _budgets.saveBudget(stored.withConfigFrom(config));
    await _afterMonthChanged(key);
  }

  Future<void> addAdditionalIncome(String key, AdditionalIncome income) async {
    final stored =
        await _budgets.getBudget(key) ??
        MonthlyBudget(monthKey: key, totalBudget: 0);
    await _budgets.saveBudget(
      stored.copyWith(additionalIncomes: [...stored.additionalIncomes, income]),
    );
    await _afterMonthChanged(key);
  }

  Future<void> removeAdditionalIncome(String key, String id) async {
    final stored = await _budgets.getBudget(key);
    if (stored == null) return;
    await _budgets.saveBudget(
      stored.copyWith(
        additionalIncomes: [
          for (final income in stored.additionalIncomes)
            if (income.id != id) income,
        ],
      ),
    );
    await _afterMonthChanged(key);
  }

  /// Un movimiento no cambia el saldo total, solo lo que hay en efectivo y
  /// en banco: no hace falta recalcular meses cerrados.
  Future<void> addTransfer(String key, MoneyTransfer transfer) async {
    final stored =
        await _budgets.getBudget(key) ??
        MonthlyBudget(monthKey: key, totalBudget: 0);
    await _budgets.saveBudget(
      stored.copyWith(transfers: [...stored.transfers, transfer]),
    );
    await _reloadBudget();
  }

  Future<void> removeTransfer(String key, String id) async {
    final stored = await _budgets.getBudget(key);
    if (stored == null) return;
    await _budgets.saveBudget(
      stored.copyWith(
        transfers: [
          for (final transfer in stored.transfers)
            if (transfer.id != id) transfer,
        ],
      ),
    );
    await _reloadBudget();
  }

  Future<void> closeMonth(String key, {required bool copyConfig}) async {
    await _closing.closeMonth(key, copyConfig: copyConfig);
    await _reloadBudget();
    await refreshPendingClose();
  }

  // ─── Expenses ────────────────────────────────────────────────────────────

  Future<void> addExpense(Expense expense) async {
    await _expensesRepo.add(expense);
    await _afterMonthChanged(MonthKey.of(expense.date));
    _refreshIfLinked(expense);
  }

  Future<void> updateExpense(Expense previous, Expense updated) async {
    await _expensesRepo.update(updated);
    final keys = {
      MonthKey.of(previous.date),
      MonthKey.of(updated.date),
    }.toList()..sort();
    for (final key in keys) {
      await _afterMonthChanged(key);
    }
    _refreshIfLinked(updated);
  }

  Future<void> deleteExpense(Expense expense) async {
    await _expensesRepo.delete(expense.id);
    await _afterMonthChanged(MonthKey.of(expense.date));
    _refreshIfLinked(expense);
  }

  /// Un gasto ligado a un esperado cambia lo pagado de este: se recarga la
  /// lista en segundo plano.
  void _refreshIfLinked(Expense expense) {
    if (expense.recurringId != null) unawaited(refreshRecurring());
  }

  /// Tras cambiar datos de [key]: recalcula saldos de meses cerrados y
  /// refresca el presupuesto visible (su saldo arrastrado pudo cambiar).
  Future<void> _afterMonthChanged(String key) async {
    await _closing.propagateFrom(key);
    await _reloadBudget();
  }

  Future<void> _reloadBudget() async {
    final generation = _loadGeneration;
    final budget = await _budgets.getBudget(monthKey);
    if (generation != _loadGeneration) return;
    _budget = budget;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _expensesSub?.cancel();
    super.dispose();
  }
}

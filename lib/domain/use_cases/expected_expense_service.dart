import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/recurring_expense.dart';

/// Un gasto esperado de un mes ([monthKey]): su fecha, si ya llegó (hoy o
/// antes) y cuánto se pagó ya de él en ese mes.
typedef ExpectedItem = ({
  RecurringExpense item,
  DateTime date,
  bool isDue,
  String monthKey,
  double paid,
});

extension ExpectedItemAmounts on ExpectedItem {
  /// Lo que falta por pagar del monto esperado (nunca negativo).
  double get remaining => (item.amount - paid).clamp(0.0, double.infinity);
}

/// Gastos esperados (mensuales o únicos) que el usuario paga (de una vez o
/// en partes) con el monto real, o cierra sin más pagos. Nada se registra solo.
class ExpectedExpenseService {
  ExpectedExpenseService({
    required RecurringExpenseRepository recurring,
    required ExpenseRepository expenses,
  }) : _recurring = recurring,
       _expenses = expenses;

  final RecurringExpenseRepository _recurring;
  final ExpenseRepository _expenses;

  /// Gastos esperados de [monthKey] aún sin registrar ni omitir, más los del
  /// mes anterior que quedaron sin confirmar (vencidos), ordenados por fecha.
  /// `isDue` indica que su día ya llegó en [today].
  Future<List<ExpectedItem>> pendingFor(String monthKey, DateTime today) async {
    final todayDate = DateTime(today.year, today.month, today.day);
    final previous = MonthKey.previous(monthKey);
    final items = await _recurring.getAll();
    if (items.isEmpty) return const [];
    final paidPrevious = _paidByItem(await _expenses.getMonth(previous));
    final paidCurrent = _paidByItem(await _expenses.getMonth(monthKey));
    final pending = <ExpectedItem>[];
    for (final item in items) {
      // Mes anterior sin pagar: no desaparece al cambiar de mes. Se mira
      // lastGeneratedMonth directamente (y no isGeneratedFor) porque solo se
      // guarda el último mes: confirmar primero el mes actual cierra también
      // el anterior. Es aceptable porque la UI lista antes el vencido.
      final last = item.lastGeneratedMonth;
      if (item.appliesTo(previous) &&
          (last == null || last.compareTo(previous) < 0)) {
        pending.add((
          item: item,
          date: item.dateIn(previous),
          isDue: true,
          monthKey: previous,
          paid: paidPrevious[item.id] ?? 0,
        ));
      }
      if (!item.appliesTo(monthKey) || item.isGeneratedFor(monthKey)) continue;
      final date = item.dateIn(monthKey);
      final day = DateTime(date.year, date.month, date.day);
      pending.add((
        item: item,
        date: date,
        isDue: !day.isAfter(todayDate),
        monthKey: monthKey,
        paid: paidCurrent[item.id] ?? 0,
      ));
    }
    pending.sort((a, b) => a.date.compareTo(b.date));
    return pending;
  }

  /// Suma de los gastos de cada esperado (por `recurringId`).
  static Map<String, double> _paidByItem(List<Expense> expenses) {
    final paid = <String, double>{};
    for (final expense in expenses) {
      final id = expense.recurringId;
      if (id != null) paid[id] = (paid[id] ?? 0) + expense.amount;
    }
    return paid;
  }

  /// Registra un pago de [amount] para [item] en [monthKey]. Con [close] el
  /// esperado queda pagado (deja de listarse); si no, sigue abierto para más
  /// pagos.
  Future<Expense> pay(
    RecurringExpense item,
    String monthKey, {
    required double amount,
    DateTime? date,
    bool close = true,
  }) async {
    final expense = Expense(
      id: await _paymentId(item, monthKey),
      amount: amount,
      categoryId: item.categoryId,
      description: item.description,
      date: date ?? item.dateIn(monthKey),
      paymentMethod: item.paymentMethod,
      recurringId: item.id,
    );
    await _expenses.add(expense);
    if (close) {
      await _recurring.save(item.copyWith(lastGeneratedMonth: monthKey));
    }
    return expense;
  }

  /// El primer pago usa un id fijo por esperado y mes (como antes de existir
  /// los pagos parciales); los siguientes reciben el primer sufijo libre, así
  /// nunca pisan un pago anterior.
  Future<String> _paymentId(RecurringExpense item, String monthKey) async {
    final base = 'rec_${item.id}_$monthKey';
    final existing = (await _expenses.getMonth(
      monthKey,
    )).where((e) => e.recurringId == item.id).map((e) => e.id).toSet();
    if (existing.isEmpty) return base;
    for (var n = 2; ; n++) {
      final candidate = '${base}_$n';
      if (!existing.contains(candidate)) return candidate;
    }
  }

  /// Vuelve a dejar [item] pendiente en [monthKey] (p. ej. se cerró por
  /// error). Los pagos ya anotados se conservan y siguen contando.
  Future<void> reopen(RecurringExpense item, String monthKey) =>
      _recurring.save(
        item.copyWith(lastGeneratedMonth: MonthKey.previous(monthKey)),
      );

  /// Cierra [item] en [monthKey] sin registrar más pagos (los ya hechos se
  /// conservan).
  Future<void> skip(RecurringExpense item, String monthKey) =>
      _recurring.save(item.copyWith(lastGeneratedMonth: monthKey));
}

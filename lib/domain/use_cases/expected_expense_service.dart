import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/recurring_expense.dart';

/// Un gasto esperado de un mes ([monthKey]): su fecha y si ya llegó (hoy o
/// antes).
typedef ExpectedItem = ({
  RecurringExpense item,
  DateTime date,
  bool isDue,
  String monthKey,
});

/// Gastos esperados (mensuales o únicos) que el usuario confirma con el monto
/// real u omite. Nada se registra solo.
class ExpectedExpenseService {
  ExpectedExpenseService({
    required RecurringExpenseRepository recurring,
    required ExpenseRepository expenses,
  })  : _recurring = recurring,
        _expenses = expenses;

  final RecurringExpenseRepository _recurring;
  final ExpenseRepository _expenses;

  /// Gastos esperados de [monthKey] aún sin registrar ni omitir, más los del
  /// mes anterior que quedaron sin confirmar (vencidos), ordenados por fecha.
  /// `isDue` indica que su día ya llegó en [today].
  Future<List<ExpectedItem>> pendingFor(String monthKey, DateTime today) async {
    final todayDate = DateTime(today.year, today.month, today.day);
    final previous = MonthKey.previous(monthKey);
    final pending = <ExpectedItem>[];
    for (final item in await _recurring.getAll()) {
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
      ));
    }
    pending.sort((a, b) => a.date.compareTo(b.date));
    return pending;
  }

  /// Registra [item] en [monthKey] con el monto real [amount].
  Future<Expense> confirm(
    RecurringExpense item,
    String monthKey, {
    required double amount,
    DateTime? date,
  }) async {
    // Id fijo por gasto esperado y mes: confirmar de nuevo (o perder el
    // guardado de lastGeneratedMonth) reescribe el mismo gasto.
    final expense = Expense(
      id: 'rec_${item.id}_$monthKey',
      amount: amount,
      categoryId: item.categoryId,
      description: item.description,
      date: date ?? item.dateIn(monthKey),
      paymentMethod: item.paymentMethod,
      recurringId: item.id,
    );
    await _expenses.add(expense);
    await _recurring.save(item.copyWith(lastGeneratedMonth: monthKey));
    return expense;
  }

  /// Omite [item] en [monthKey] sin registrar gasto.
  Future<void> skip(RecurringExpense item, String monthKey) =>
      _recurring.save(item.copyWith(lastGeneratedMonth: monthKey));
}

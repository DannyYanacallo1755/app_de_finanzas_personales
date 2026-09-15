import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/recurring_expense.dart';

/// Convierte gastos fijos en gastos reales cuando llega su día.
class RecurringExpenseGenerator {
  RecurringExpenseGenerator({
    required RecurringExpenseRepository recurring,
    required ExpenseRepository expenses,
  })  : _recurring = recurring,
        _expenses = expenses;

  final RecurringExpenseRepository _recurring;
  final ExpenseRepository _expenses;

  /// Registra los gastos fijos de [monthKey] cuyo día ya llegó en [today] y
  /// que aún no se registraron ese mes. Devuelve los gastos creados.
  ///
  /// Solo mira [monthKey]: si la app no se abre en todo un mes, los gastos
  /// fijos de ese mes no se crean solos (se pueden añadir desde su cierre).
  Future<List<Expense>> generateDue(String monthKey, DateTime today) async {
    final todayDate = DateTime(today.year, today.month, today.day);
    final created = <Expense>[];
    for (final item in await _recurring.getAll()) {
      if (!item.appliesTo(monthKey) || item.isGeneratedFor(monthKey)) continue;
      final date = item.dateIn(monthKey);
      if (DateTime(date.year, date.month, date.day).isAfter(todayDate)) {
        continue;
      }
      // Id fijo por gasto fijo y mes: si se pierde el guardado de
      // lastGeneratedMonth y se vuelve a generar, se reescribe el mismo gasto.
      final expense = Expense(
        id: 'rec_${item.id}_$monthKey',
        amount: item.amount,
        categoryId: item.categoryId,
        description: item.description,
        date: date,
        paymentMethod: item.paymentMethod,
        recurringId: item.id,
      );
      await _expenses.add(expense);
      await _recurring.save(item.copyWith(lastGeneratedMonth: monthKey));
      created.add(expense);
    }
    return created;
  }

  /// Gastos fijos de [monthKey] que todavía no se registraron.
  Future<List<RecurringExpense>> pending(String monthKey) async {
    final all = await _recurring.getAll();
    return all
        .where((item) =>
            item.appliesTo(monthKey) && !item.isGeneratedFor(monthKey))
        .toList();
  }
}

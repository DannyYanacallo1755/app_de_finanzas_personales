import 'package:contador/domain/models/recurring_expense.dart';

abstract class RecurringExpenseRepository {
  /// Todos los gastos fijos, ordenados por día del mes, en vivo.
  Stream<List<RecurringExpense>> watchAll();

  /// Todos los gastos fijos, ordenados por día del mes, una sola vez.
  Future<List<RecurringExpense>> getAll();

  /// Crea el gasto fijo si su `id` está vacío; si no, lo reemplaza.
  Future<void> save(RecurringExpense item);

  Future<void> delete(String id);
}

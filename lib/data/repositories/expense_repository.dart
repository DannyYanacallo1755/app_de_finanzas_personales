import 'package:contador/domain/models/expense.dart';

abstract class ExpenseRepository {
  /// Gastos del mes, del más reciente al más antiguo, en vivo.
  Stream<List<Expense>> watchMonth(String monthKey);

  /// Gastos del mes, del más reciente al más antiguo, una sola vez.
  Future<List<Expense>> getMonth(String monthKey);

  Future<void> add(Expense expense);

  Future<void> update(Expense expense);

  Future<void> delete(String id);
}

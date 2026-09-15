import 'package:contador/domain/models/recurring_expense.dart';

/// Las escrituras terminan en cuanto quedan en cola localmente; no esperan la
/// confirmación del servidor (las lecturas ya incluyen lo pendiente).
abstract class RecurringExpenseRepository {
  /// Todos los gastos fijos, ordenados por día del mes, en vivo.
  Stream<List<RecurringExpense>> watchAll();

  /// Todos los gastos fijos, ordenados por día del mes, una sola vez.
  Future<List<RecurringExpense>> getAll();

  /// Crea el gasto fijo si su `id` está vacío; si no, lo reemplaza.
  /// Returns once the write is queued locally; server acknowledgement is not
  /// awaited.
  Future<void> save(RecurringExpense item);

  /// Returns once the write is queued locally; server acknowledgement is not
  /// awaited.
  Future<void> delete(String id);
}

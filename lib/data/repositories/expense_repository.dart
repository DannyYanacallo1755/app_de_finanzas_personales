import 'package:contador/domain/models/expense.dart';

/// Las escrituras terminan en cuanto quedan en cola localmente; no esperan la
/// confirmación del servidor (las lecturas ya incluyen lo pendiente).
abstract class ExpenseRepository {
  /// Gastos del mes, del más reciente al más antiguo, en vivo.
  Stream<List<Expense>> watchMonth(String monthKey);

  /// Gastos del mes, del más reciente al más antiguo, una sola vez.
  Future<List<Expense>> getMonth(String monthKey);

  /// Crea el gasto. Si su `id` no está vacío se guarda con ese id
  /// (idempotente: repetirlo no crea un segundo gasto).
  /// Returns once the write is queued locally; server acknowledgement is not
  /// awaited.
  Future<void> add(Expense expense);

  /// Returns once the write is queued locally; server acknowledgement is not
  /// awaited.
  Future<void> update(Expense expense);

  /// Returns once the write is queued locally; server acknowledgement is not
  /// awaited.
  Future<void> delete(String id);
}

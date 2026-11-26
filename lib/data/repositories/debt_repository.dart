import 'package:contador/domain/models/debt.dart';

/// Las escrituras terminan en cuanto quedan en cola localmente; no esperan la
/// confirmación del servidor (las lecturas ya incluyen lo pendiente).
abstract class DebtRepository {
  /// Todas las deudas, de la más reciente a la más antigua, en vivo.
  Stream<List<Debt>> watchAll();

  /// Todas las deudas, de la más reciente a la más antigua, una sola vez.
  Future<List<Debt>> getAll();

  Future<Debt?> get(String id);

  /// Guarda con su `id` (generado en el cliente); la reemplaza si existe.
  Future<void> save(Debt debt);

  Future<void> delete(String id);
}

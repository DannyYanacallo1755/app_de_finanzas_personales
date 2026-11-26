import 'month_key.dart';
import 'monthly_budget.dart';

/// Estado de un mes tal como se muestra en el calendario de meses.
enum MonthStatus {
  /// Mes pasado cerrado: solo lectura.
  closed,

  /// Mes pasado con datos que aún no se cerró (sigue editable).
  openPast,

  /// El mes en curso.
  current,

  /// Mes pasado sin datos.
  empty,

  /// Mes que todavía no llega: no se puede abrir.
  future,
}

/// Clasifica el mes [key] (`yyyy-MM`) según su [budget] y la fecha [now].
MonthStatus monthStatusOf(String key, MonthlyBudget? budget, DateTime now) {
  final current = MonthKey.of(now);
  final cmp = key.compareTo(current);
  if (cmp > 0) return MonthStatus.future;
  if (cmp == 0) return MonthStatus.current;
  if (budget == null) return MonthStatus.empty;
  return budget.closed ? MonthStatus.closed : MonthStatus.openPast;
}

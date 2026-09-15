import 'dart:math' as math;

import 'package:contador/domain/models/money.dart';
import 'package:contador/domain/models/month_summary.dart';

/// Cambio del gasto de una categoría entre dos meses.
class CategoryChange {
  const CategoryChange({
    required this.categoryId,
    required this.previous,
    required this.current,
  });

  final String categoryId;
  final double previous;
  final double current;

  double get difference => Money.round(current - previous);

  /// Variación porcentual, o `null` si el mes anterior no tuvo gasto.
  double? get percent =>
      previous == 0 ? null : (current - previous) / previous * 100;
}

/// Resúmenes de meses consecutivos, del más antiguo al más reciente.
class MonthComparison {
  MonthComparison(this.months) : assert(months.isNotEmpty);

  final List<MonthSummary> months;

  MonthSummary get current => months.last;

  MonthSummary? get previous =>
      months.length > 1 ? months[months.length - 2] : null;

  /// Mayor ingreso o gasto de todos los meses (escala del gráfico).
  double get maxAmount => months.fold(
      0.0, (m, s) => math.max(m, math.max(s.totalIncome, s.totalSpent)));

  double get averageSpent => Money.round(
      months.fold(0.0, (sum, s) => sum + s.totalSpent) / months.length);

  /// Cambios por categoría entre el mes anterior y el actual, de mayor a
  /// menor diferencia absoluta.
  List<CategoryChange> get categoryChanges {
    final prev = previous;
    if (prev == null) return const [];
    final ids = {
      ...prev.spentByCategory.keys,
      ...current.spentByCategory.keys,
    };
    return ids
        .map((id) => CategoryChange(
              categoryId: id,
              previous: prev.spentByCategory[id] ?? 0,
              current: current.spentByCategory[id] ?? 0,
            ))
        .toList()
      ..sort((a, b) => b.difference.abs().compareTo(a.difference.abs()));
  }
}

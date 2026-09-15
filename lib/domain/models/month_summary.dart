import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/money.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/payment_method.dart';

/// Foto de un mes: saldo arrastrado, ingresos y gastos. Sin I/O.
class MonthSummary {
  const MonthSummary({
    required this.monthKey,
    required this.carryOver,
    required this.baseIncome,
    required this.additionalIncome,
    required this.totalBudget,
    required this.totalSpent,
    required this.spentByCategory,
    required this.spentByMethod,
    required this.expenseCount,
  });

  factory MonthSummary.from({
    required String monthKey,
    required MonthlyBudget? budget,
    required List<Expense> expenses,
  }) {
    final byCategory = <String, double>{};
    final byMethod = <PaymentMethod, double>{};
    var spent = 0.0;
    for (final e in expenses) {
      spent += e.amount;
      byCategory[e.categoryId] = (byCategory[e.categoryId] ?? 0) + e.amount;
      final method = e.paymentMethod;
      if (method != null) {
        byMethod[method] = (byMethod[method] ?? 0) + e.amount;
      }
    }
    return MonthSummary(
      monthKey: monthKey,
      carryOver: budget?.carryOver ?? 0,
      baseIncome: budget?.income ?? 0,
      additionalIncome: budget?.totalAdditionalIncome ?? 0,
      totalBudget: budget?.totalBudget ?? 0,
      totalSpent: Money.round(spent),
      spentByCategory: byCategory.map((k, v) => MapEntry(k, Money.round(v))),
      spentByMethod: byMethod.map((k, v) => MapEntry(k, Money.round(v))),
      expenseCount: expenses.length,
    );
  }

  final String monthKey;
  final double carryOver;
  final double baseIncome;
  final double additionalIncome;
  final double totalBudget;
  final double totalSpent;
  final Map<String, double> spentByCategory;

  /// Gastado por método de pago (solo gastos con método indicado).
  final Map<PaymentMethod, double> spentByMethod;
  final int expenseCount;

  double get totalIncome => baseIncome + additionalIncome;

  /// Dinero con el que se contó en el mes: saldo anterior + ingresos.
  double get available => Money.round(carryOver + totalIncome);

  /// Lo que queda (o falta, si es negativo). Es lo que pasa al mes siguiente.
  double get balance => Money.round(available - totalSpent);

  bool get isOverBudget => totalBudget > 0 && totalSpent > totalBudget;

  /// Categorías de mayor a menor gasto.
  List<MapEntry<String, double>> get topCategories =>
      spentByCategory.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
}

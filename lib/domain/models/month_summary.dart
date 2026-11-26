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
    this.debtIn = 0,
    this.debtOut = 0,
    this.spentOnCredit = 0,
  });

  factory MonthSummary.from({
    required String monthKey,
    required MonthlyBudget? budget,
    required List<Expense> expenses,
  }) {
    final byCategory = <String, double>{};
    final byMethod = <PaymentMethod, double>{};
    var spent = 0.0;
    var onCredit = 0.0;
    for (final e in expenses) {
      spent += e.amount;
      if (e.isOnCredit) onCredit += e.amount;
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
      debtIn: Money.round(budget?.debtIn ?? 0),
      debtOut: Money.round(budget?.debtOut ?? 0),
      spentOnCredit: Money.round(onCredit),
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

  /// Préstamos recibidos en el mes (suman al saldo, no son ingresos).
  final double debtIn;

  /// Abonos a deudas en el mes (restan del saldo, no son gasto).
  final double debtOut;

  /// Parte de [totalSpent] que se debe: cuenta en el presupuesto pero el
  /// dinero aún no salió.
  final double spentOnCredit;

  double get totalIncome => baseIncome + additionalIncome;

  /// Dinero con el que se contó en el mes: saldo anterior + ingresos.
  double get available => Money.round(carryOver + totalIncome);

  /// Lo que queda (o falta, si es negativo). Es lo que pasa al mes siguiente.
  /// Los préstamos suman y los abonos restan; lo gastado a deber no resta
  /// hasta que se abona.
  double get balance =>
      Money.round(available + debtIn - debtOut - (totalSpent - spentOnCredit));

  bool get isOverBudget => totalBudget > 0 && totalSpent > totalBudget;

  /// Categorías de mayor a menor gasto.
  List<MapEntry<String, double>> get topCategories =>
      spentByCategory.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
}

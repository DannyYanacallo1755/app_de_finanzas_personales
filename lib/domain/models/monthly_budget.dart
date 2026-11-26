import 'package:cloud_firestore/cloud_firestore.dart';

import 'additional_income.dart';
import 'debt_movement.dart';
import 'money_transfer.dart';
import 'payment_method.dart';

class MonthlyBudget {
  final String monthKey; // format: yyyy-MM
  final double income; // ingreso base del mes
  final double incomeCash;
  final double incomeBank;
  final bool splitIncome;
  final List<AdditionalIncome> additionalIncomes;

  /// Retiros y depósitos entre efectivo y banco del mes.
  final List<MoneyTransfer> transfers;

  /// Dinero de deudas del mes: préstamos recibidos (+) y abonos (−).
  final List<DebtMovement> debtMovements;
  final double totalBudget;
  final bool useCategoryBudgets;
  final Map<String, double> categoryBudgets;
  final bool splitByFortnight;
  final Map<String, double> fortnightBudgets; // '1' y '2'
  final Map<String, double>
  categoryBudgetsF1; // presupuesto por cat — 1ª quincena
  final Map<String, double>
  categoryBudgetsF2; // presupuesto por cat — 2ª quincena
  final double
  carryOver; // saldo que viene del mes anterior (puede ser negativo)
  final String? carryOverFrom; // monthKey del que viene carryOver
  final bool closed;
  final DateTime? closedAt;
  final double? closingBalance; // saldo final calculado al cerrar

  /// El usuario decidió no cerrar este mes: no se vuelve a proponer el cierre
  /// (sigue abierto y puede cerrarse a mano desde el menú).
  final bool closeDismissed;

  MonthlyBudget({
    required this.monthKey,
    this.income = 0.0,
    this.incomeCash = 0.0,
    this.incomeBank = 0.0,
    this.splitIncome = false,
    this.additionalIncomes = const [],
    this.transfers = const [],
    this.debtMovements = const [],
    required this.totalBudget,
    this.useCategoryBudgets = false,
    this.categoryBudgets = const {},
    this.splitByFortnight = false,
    this.fortnightBudgets = const {},
    this.categoryBudgetsF1 = const {},
    this.categoryBudgetsF2 = const {},
    this.carryOver = 0.0,
    this.carryOverFrom,
    this.closed = false,
    this.closedAt,
    this.closingBalance,
    this.closeDismissed = false,
  });

  double get totalAssigned => categoryBudgets.values.fold(0.0, (s, v) => s + v);

  double get totalAdditionalIncome =>
      additionalIncomes.fold(0.0, (s, e) => s + e.amount);

  double get totalIncome => income + totalAdditionalIncome;

  /// Aún no se configuró: sin ingreso base ni presupuesto (puede tener ya
  /// ingresos extra o movimientos anotados).
  bool get isUnconfigured =>
      income == 0 &&
      !splitIncome &&
      totalBudget == 0 &&
      categoryBudgets.isEmpty &&
      fortnightBudgets.isEmpty;

  /// Préstamos recibidos en el mes.
  double get debtIn => debtMovements
      .where((m) => m.amount > 0)
      .fold(0.0, (s, m) => s + m.amount);

  /// Abonos a deudas en el mes (positivo; solo la parte que baja la deuda).
  double get debtOut => debtMovements
      .where((m) => m.amount < 0)
      .fold(0.0, (s, m) => s - m.amount);

  /// Dinero con el que se cuenta en el mes: saldo anterior + ingresos.
  double get available => carryOver + totalIncome;

  /// Hay algo que contar por separado en efectivo o banco: el ingreso base
  /// repartido, un ingreso extra con método o un movimiento.
  bool get hasMethodBreakdown =>
      splitIncome ||
      transfers.isNotEmpty ||
      debtMovements.isNotEmpty ||
      additionalIncomes.any((income) => income.method != null);

  /// Lo que entró a [method] este mes: su parte del ingreso base, los
  /// ingresos extra con ese método y los movimientos (retiros suman al
  /// efectivo y restan al banco; depósitos, al revés).
  double availableByMethod(PaymentMethod method) {
    var total = splitIncome
        ? (method == PaymentMethod.cash ? incomeCash : incomeBank)
        : 0.0;
    for (final income in additionalIncomes) {
      if (income.method == method) total += income.amount;
    }
    for (final transfer in transfers) {
      total += transfer.effectOn(method);
    }
    for (final movement in debtMovements) {
      if (movement.method == method) total += movement.amount;
    }
    return total;
  }

  Map<String, dynamic> toMap() => {
    'income': income,
    'incomeCash': incomeCash,
    'incomeBank': incomeBank,
    'splitIncome': splitIncome,
    'additionalIncomes': additionalIncomes.map((e) => e.toMap()).toList(),
    'transfers': transfers.map((e) => e.toMap()).toList(),
    'debtMovements': debtMovements.map((e) => e.toMap()).toList(),
    'totalBudget': totalBudget,
    'useCategoryBudgets': useCategoryBudgets,
    'categoryBudgets': categoryBudgets,
    'splitByFortnight': splitByFortnight,
    'fortnightBudgets': fortnightBudgets,
    'categoryBudgetsF1': categoryBudgetsF1,
    'categoryBudgetsF2': categoryBudgetsF2,
    'carryOver': carryOver,
    'carryOverFrom': carryOverFrom,
    'closed': closed,
    'closedAt': closedAt == null ? null : Timestamp.fromDate(closedAt!),
    'closingBalance': closingBalance,
    'closeDismissed': closeDismissed,
  };

  factory MonthlyBudget.fromMap(String monthKey, Map<String, dynamic> data) {
    return MonthlyBudget(
      monthKey: monthKey,
      income: (data['income'] as num?)?.toDouble() ?? 0.0,
      incomeCash: (data['incomeCash'] as num?)?.toDouble() ?? 0.0,
      incomeBank: (data['incomeBank'] as num?)?.toDouble() ?? 0.0,
      splitIncome: data['splitIncome'] as bool? ?? false,
      additionalIncomes:
          (data['additionalIncomes'] as List<dynamic>?)
              ?.map((e) => AdditionalIncome.fromMap(e as Map<String, dynamic>))
              .toList() ??
          [],
      transfers:
          (data['transfers'] as List<dynamic>?)
              ?.map((e) => MoneyTransfer.fromMap(e as Map<String, dynamic>))
              .toList() ??
          [],
      debtMovements:
          (data['debtMovements'] as List<dynamic>?)
              ?.map((e) => DebtMovement.fromMap(e as Map<String, dynamic>))
              .toList() ??
          [],
      totalBudget: (data['totalBudget'] as num?)?.toDouble() ?? 0.0,
      useCategoryBudgets: data['useCategoryBudgets'] as bool? ?? false,
      categoryBudgets:
          (data['categoryBudgets'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, (v as num).toDouble()),
          ) ??
          {},
      splitByFortnight: data['splitByFortnight'] as bool? ?? false,
      fortnightBudgets:
          (data['fortnightBudgets'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, (v as num).toDouble()),
          ) ??
          {},
      categoryBudgetsF1:
          (data['categoryBudgetsF1'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, (v as num).toDouble()),
          ) ??
          {},
      categoryBudgetsF2:
          (data['categoryBudgetsF2'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, (v as num).toDouble()),
          ) ??
          {},
      carryOver: (data['carryOver'] as num?)?.toDouble() ?? 0.0,
      carryOverFrom: data['carryOverFrom'] as String?,
      closed: data['closed'] as bool? ?? false,
      closedAt: (data['closedAt'] as Timestamp?)?.toDate(),
      closingBalance: (data['closingBalance'] as num?)?.toDouble(),
      closeDismissed: data['closeDismissed'] as bool? ?? false,
    );
  }

  MonthlyBudget copyWith({
    double? income,
    double? incomeCash,
    double? incomeBank,
    bool? splitIncome,
    List<AdditionalIncome>? additionalIncomes,
    List<MoneyTransfer>? transfers,
    List<DebtMovement>? debtMovements,
    double? totalBudget,
    bool? useCategoryBudgets,
    Map<String, double>? categoryBudgets,
    bool? splitByFortnight,
    Map<String, double>? fortnightBudgets,
    Map<String, double>? categoryBudgetsF1,
    Map<String, double>? categoryBudgetsF2,
    double? carryOver,
    String? carryOverFrom,
    bool? closed,
    DateTime? closedAt,
    double? closingBalance,
    bool? closeDismissed,
  }) {
    return MonthlyBudget(
      monthKey: monthKey,
      income: income ?? this.income,
      incomeCash: incomeCash ?? this.incomeCash,
      incomeBank: incomeBank ?? this.incomeBank,
      splitIncome: splitIncome ?? this.splitIncome,
      additionalIncomes: additionalIncomes ?? this.additionalIncomes,
      transfers: transfers ?? this.transfers,
      debtMovements: debtMovements ?? this.debtMovements,
      totalBudget: totalBudget ?? this.totalBudget,
      useCategoryBudgets: useCategoryBudgets ?? this.useCategoryBudgets,
      categoryBudgets: categoryBudgets ?? this.categoryBudgets,
      splitByFortnight: splitByFortnight ?? this.splitByFortnight,
      fortnightBudgets: fortnightBudgets ?? this.fortnightBudgets,
      categoryBudgetsF1: categoryBudgetsF1 ?? this.categoryBudgetsF1,
      categoryBudgetsF2: categoryBudgetsF2 ?? this.categoryBudgetsF2,
      carryOver: carryOver ?? this.carryOver,
      carryOverFrom: carryOverFrom ?? this.carryOverFrom,
      closed: closed ?? this.closed,
      closedAt: closedAt ?? this.closedAt,
      closingBalance: closingBalance ?? this.closingBalance,
      closeDismissed: closeDismissed ?? this.closeDismissed,
    );
  }

  /// Configuración reutilizable en otro mes: sin ingresos extra, sin saldo
  /// arrastrado y sin estado de cierre.
  MonthlyBudget asTemplateFor(String otherMonthKey) => MonthlyBudget(
    monthKey: otherMonthKey,
    income: income,
    incomeCash: incomeCash,
    incomeBank: incomeBank,
    splitIncome: splitIncome,
    totalBudget: totalBudget,
    useCategoryBudgets: useCategoryBudgets,
    categoryBudgets: Map.of(categoryBudgets),
    splitByFortnight: splitByFortnight,
    fortnightBudgets: Map.of(fortnightBudgets),
    categoryBudgetsF1: Map.of(categoryBudgetsF1),
    categoryBudgetsF2: Map.of(categoryBudgetsF2),
  );

  /// Aplica la configuración editada en pantalla conservando el estado del
  /// mes (saldo arrastrado, movimientos y cierre), que la pantalla de
  /// configuración no conoce.
  MonthlyBudget withConfigFrom(MonthlyBudget config) => config
      .asTemplateFor(monthKey)
      .copyWith(
        additionalIncomes: config.additionalIncomes,
        transfers: transfers,
        debtMovements: debtMovements,
        carryOver: carryOver,
        carryOverFrom: carryOverFrom,
        closed: closed,
        closedAt: closedAt,
        closingBalance: closingBalance,
        closeDismissed: closeDismissed,
      );
}

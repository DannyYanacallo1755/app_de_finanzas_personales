import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/payment_method.dart';

/// Datos editables de un gasto esperado (lo que devuelve el formulario).
typedef RecurringDraft = ({
  double amount,
  String categoryId,
  String description,
  int dayOfMonth,
  PaymentMethod? paymentMethod,

  /// Fecha única; `null` = se repite cada mes.
  DateTime? onDate,
});

/// Gasto esperado: se repite cada mes (arriendo, internet…) o toca una sola
/// vez en [onDate].
class RecurringExpense {
  const RecurringExpense({
    required this.id,
    required this.amount,
    required this.categoryId,
    required this.description,
    required this.dayOfMonth,
    this.paymentMethod,
    this.active = true,
    this.startMonth,
    this.lastGeneratedMonth,
    this.onDate,
  });

  factory RecurringExpense.fromDraft(
    RecurringDraft draft, {
    String id = '',
    bool active = true,
    String? startMonth,
    String? lastGeneratedMonth,
  }) =>
      RecurringExpense(
        id: id,
        amount: draft.amount,
        categoryId: draft.categoryId,
        description: draft.description,
        dayOfMonth: draft.dayOfMonth,
        paymentMethod: draft.paymentMethod,
        active: active,
        startMonth: startMonth,
        lastGeneratedMonth: lastGeneratedMonth,
        onDate: draft.onDate,
      );

  factory RecurringExpense.fromMap(String id, Map<String, dynamic> data) =>
      RecurringExpense(
        id: id,
        amount: (data['amount'] as num?)?.toDouble() ?? 0,
        categoryId: data['categoryId'] as String? ?? 'other',
        description: data['description'] as String? ?? '',
        dayOfMonth: (data['dayOfMonth'] as num?)?.toInt() ?? 1,
        paymentMethod:
            PaymentMethod.fromName(data['paymentMethod'] as String?),
        active: data['active'] as bool? ?? true,
        startMonth: data['startMonth'] as String?,
        lastGeneratedMonth: data['lastGeneratedMonth'] as String?,
        onDate: (data['onDate'] as Timestamp?)?.toDate(),
      );

  final String id;
  final double amount;
  final String categoryId;
  final String description;

  /// Día del mes (1-31). En meses más cortos se usa el último día.
  final int dayOfMonth;
  final PaymentMethod? paymentMethod;
  final bool active;

  /// Primer mes (`yyyy-MM`) en que aplica.
  final String? startMonth;

  /// Último mes (`yyyy-MM`) en que ya se registró (o se omitió) el gasto.
  final String? lastGeneratedMonth;

  /// Fecha del gasto si ocurre una sola vez; `null` = cada mes.
  final DateTime? onDate;

  bool get isOneTime => onDate != null;

  /// Primer mes en que se registra un gasto fijo creado en [today]: este mes
  /// si su día aún no pasó; si ya pasó, el siguiente (para no duplicar un
  /// pago que seguramente ya se anotó a mano).
  static String firstMonthFor(int dayOfMonth, DateTime today) {
    final key = MonthKey.of(today);
    return dayOfMonth >= today.day ? key : MonthKey.next(key);
  }

  bool appliesTo(String monthKey) {
    final date = onDate;
    if (date != null) return active && MonthKey.of(date) == monthKey;
    return active &&
        (startMonth == null || startMonth!.compareTo(monthKey) <= 0);
  }

  bool isGeneratedFor(String monthKey) =>
      lastGeneratedMonth != null && lastGeneratedMonth!.compareTo(monthKey) >= 0;

  /// Fecha en que toca en [monthKey].
  DateTime dateIn(String monthKey) {
    final date = onDate;
    if (date != null) return DateTime(date.year, date.month, date.day, 9);
    final last = MonthKey.lastDay(monthKey);
    return DateTime(last.year, last.month, dayOfMonth.clamp(1, last.day), 9);
  }

  RecurringDraft get draft => (
        amount: amount,
        categoryId: categoryId,
        description: description,
        dayOfMonth: dayOfMonth,
        paymentMethod: paymentMethod,
        onDate: onDate,
      );

  Map<String, dynamic> toMap() => {
        'amount': amount,
        'categoryId': categoryId,
        'description': description,
        'dayOfMonth': dayOfMonth,
        'paymentMethod': paymentMethod?.name,
        'active': active,
        'startMonth': startMonth,
        'lastGeneratedMonth': lastGeneratedMonth,
        'onDate': onDate == null ? null : Timestamp.fromDate(onDate!),
      };

  RecurringExpense copyWith({
    String? id,
    bool? active,
    String? lastGeneratedMonth,
  }) =>
      RecurringExpense(
        id: id ?? this.id,
        amount: amount,
        categoryId: categoryId,
        description: description,
        dayOfMonth: dayOfMonth,
        paymentMethod: paymentMethod,
        active: active ?? this.active,
        startMonth: startMonth,
        lastGeneratedMonth: lastGeneratedMonth ?? this.lastGeneratedMonth,
        onDate: onDate,
      );
}

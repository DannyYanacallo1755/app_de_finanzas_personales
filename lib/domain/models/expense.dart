import 'package:cloud_firestore/cloud_firestore.dart';

import 'payment_method.dart';

class Expense {
  final String id;
  final double amount;
  final String categoryId;
  final String description;
  final DateTime date;
  final PaymentMethod? paymentMethod; // null = sin especificar
  final String? recurringId; // gasto fijo que lo generó

  /// Deuda a la que pertenece: un gasto que debo (sin método) o los
  /// intereses de un abono (con método).
  final String? debtId;

  Expense({
    required this.id,
    required this.amount,
    required this.categoryId,
    required this.description,
    required this.date,
    this.paymentMethod,
    this.recurringId,
    this.debtId,
  });

  /// Gasto que debo: cuenta en el presupuesto, pero el dinero aún no sale
  /// de efectivo ni de banco (sale al abonar la deuda).
  bool get isOnCredit => debtId != null && paymentMethod == null;

  String get monthKey =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  Map<String, dynamic> toMap() => {
        'amount': amount,
        'categoryId': categoryId,
        'description': description,
        'date': Timestamp.fromDate(date),
        'paymentMethod': paymentMethod?.name,
        'recurringId': recurringId,
        'debtId': debtId,
      };

  factory Expense.fromDoc(DocumentSnapshot doc) =>
      Expense.fromMap(doc.id, doc.data() as Map<String, dynamic>);

  factory Expense.fromMap(String id, Map<String, dynamic> data) {
    return Expense(
      id: id,
      amount: (data['amount'] as num).toDouble(),
      categoryId: data['categoryId'] as String? ?? 'other',
      description: data['description'] as String? ?? '',
      date: (data['date'] as Timestamp).toDate(),
      paymentMethod: PaymentMethod.fromName(data['paymentMethod'] as String?),
      recurringId: data['recurringId'] as String?,
      debtId: data['debtId'] as String?,
    );
  }

  Expense copyWith({
    String? id,
    double? amount,
    String? categoryId,
    String? description,
    DateTime? date,
  }) {
    return Expense(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      categoryId: categoryId ?? this.categoryId,
      description: description ?? this.description,
      date: date ?? this.date,
      paymentMethod: paymentMethod,
      recurringId: recurringId,
      debtId: debtId,
    );
  }
}

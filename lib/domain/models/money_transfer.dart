import 'package:cloud_firestore/cloud_firestore.dart';

import 'payment_method.dart';

/// Dinero que cambia de lugar sin cambiar el total: un retiro del banco pasa
/// a efectivo; un depósito, al revés.
class MoneyTransfer {
  final String id;
  final double amount;
  final PaymentMethod from;
  final PaymentMethod to;
  final DateTime date;

  MoneyTransfer({
    String? id,
    required this.amount,
    required this.from,
    required this.to,
    required this.date,
  }) : id = id ?? DateTime.now().microsecondsSinceEpoch.toString();

  /// Retiro: del banco al efectivo.
  bool get isWithdrawal => from == PaymentMethod.bank;

  String get label => isWithdrawal ? 'Retiro' : 'Depósito';

  /// Cuánto suma (o resta, si es negativo) a [method].
  double effectOn(PaymentMethod method) {
    if (method == to) return amount;
    if (method == from) return -amount;
    return 0;
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'amount': amount,
    'from': from.name,
    'to': to.name,
    'date': Timestamp.fromDate(date),
  };

  factory MoneyTransfer.fromMap(Map<String, dynamic> data) => MoneyTransfer(
    id: data['id'] as String?,
    amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
    from: PaymentMethod.fromName(data['from'] as String?) ?? PaymentMethod.bank,
    to: PaymentMethod.fromName(data['to'] as String?) ?? PaymentMethod.cash,
    date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
  );
}

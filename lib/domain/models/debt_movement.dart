import 'package:cloud_firestore/cloud_firestore.dart';

import 'ids.dart';
import 'payment_method.dart';

/// Dinero de una deuda que entra o sale de efectivo/banco en un mes: el
/// préstamo recibido (positivo) o la parte de un abono que baja la deuda
/// (negativo). Vive en el documento del mes, como los movimientos.
class DebtMovement {
  DebtMovement({
    String? id,
    required this.debtId,
    this.paymentId,
    required this.amount,
    required this.method,
    required this.date,
    required this.label,
  }) : id = id ?? newId();

  final String id;
  final String debtId;

  /// Abono que lo generó; `null` en el préstamo recibido.
  final String? paymentId;

  /// Positivo: entra (préstamo). Negativo: sale (abono).
  final double amount;
  final PaymentMethod method;
  final DateTime date;

  /// Texto para listas, p. ej. "Préstamo · Banco X" o "Abono · Juan".
  final String label;

  bool get isIncoming => amount > 0;

  Map<String, dynamic> toMap() => {
    'id': id,
    'debtId': debtId,
    'paymentId': paymentId,
    'amount': amount,
    'method': method.name,
    'date': Timestamp.fromDate(date),
    'label': label,
  };

  factory DebtMovement.fromMap(Map<String, dynamic> data) => DebtMovement(
    id: data['id'] as String?,
    debtId: data['debtId'] as String? ?? '',
    paymentId: data['paymentId'] as String?,
    amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
    method:
        PaymentMethod.fromName(data['method'] as String?) ?? PaymentMethod.bank,
    date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
    label: data['label'] as String? ?? '',
  );
}

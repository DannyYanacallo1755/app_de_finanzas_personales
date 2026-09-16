import 'package:cloud_firestore/cloud_firestore.dart';

import 'payment_method.dart';

/// Ingreso aparte del base: una quincena, un bono, un reembolso…
class AdditionalIncome {
  final String id;
  final String label;
  final double amount;

  /// Dónde entró el dinero; `null` = sin especificar.
  final PaymentMethod? method;

  /// Cuándo entró; `null` en ingresos guardados antes de existir la fecha.
  final DateTime? date;

  AdditionalIncome({
    String? id,
    required this.label,
    required this.amount,
    this.method,
    this.date,
  }) : id = id ?? DateTime.now().microsecondsSinceEpoch.toString();

  Map<String, dynamic> toMap() => {
    'id': id,
    'label': label,
    'amount': amount,
    'method': method?.name,
    'date': date == null ? null : Timestamp.fromDate(date!),
  };

  factory AdditionalIncome.fromMap(Map<String, dynamic> data) {
    return AdditionalIncome(
      id: data['id'] as String?,
      label: data['label'] as String? ?? '',
      amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
      method: PaymentMethod.fromName(data['method'] as String?),
      date: (data['date'] as Timestamp?)?.toDate(),
    );
  }
}

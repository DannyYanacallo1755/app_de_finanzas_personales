import 'package:cloud_firestore/cloud_firestore.dart';

import 'ids.dart';
import 'money.dart';
import 'payment_method.dart';

enum DebtKind {
  /// Me prestaron dinero: entra a efectivo/banco y queda la deuda.
  loan('Préstamo'),

  /// Alguien pagó por mí (o compré con tarjeta): es un gasto que debo.
  owed('Gasto que debo');

  const DebtKind(this.label);

  final String label;

  static DebtKind fromName(String? name) =>
      values.asNameMap()[name] ?? DebtKind.loan;
}

enum DebtStatus {
  open,
  paid,

  /// Cerrada sin terminar de pagar (me la perdonaron).
  forgiven;

  static DebtStatus fromName(String? name) =>
      values.asNameMap()[name] ?? DebtStatus.open;
}

/// Cuota mensual sugerida: aparece en "Por pagar" cada mes en [dayOfMonth].
class Installment {
  const Installment({required this.amount, required this.dayOfMonth});

  final double amount;

  /// 1–31; en meses más cortos se usa el último día.
  final int dayOfMonth;

  Map<String, dynamic> toMap() => {'amount': amount, 'dayOfMonth': dayOfMonth};

  factory Installment.fromMap(Map<String, dynamic> data) => Installment(
    amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
    dayOfMonth: (data['dayOfMonth'] as num?)?.toInt() ?? 1,
  );
}

/// Un abono a una deuda. Si se pagó más de lo que faltaba, [interest] es la
/// diferencia y se registra como gasto en "Intereses".
class DebtPayment {
  DebtPayment({
    String? id,
    required this.amount,
    required this.principal,
    required this.date,
    required this.method,
  }) : id = id ?? newId();

  final String id;

  /// Total pagado.
  final double amount;

  /// Parte que baja la deuda.
  final double principal;
  final DateTime date;
  final PaymentMethod method;

  double get interest => Money.round(amount - principal);

  /// Id del gasto de intereses de este abono (si hubo intereses).
  String get interestExpenseId => 'int_$id';

  Map<String, dynamic> toMap() => {
    'id': id,
    'amount': amount,
    'principal': principal,
    'date': Timestamp.fromDate(date),
    'method': method.name,
  };

  factory DebtPayment.fromMap(Map<String, dynamic> data) => DebtPayment(
    id: data['id'] as String?,
    amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
    principal: (data['principal'] as num?)?.toDouble() ?? 0.0,
    date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
    method:
        PaymentMethod.fromName(data['method'] as String?) ?? PaymentMethod.bank,
  );
}

/// Algo que debo: un préstamo recibido o un gasto que alguien pagó por mí.
class Debt {
  const Debt({
    required this.id,
    required this.kind,
    required this.title,
    this.contactId,
    this.contactName,
    required this.amount,
    required this.date,
    this.dueDate,
    this.method,
    this.expenseId,
    this.installment,
    this.payments = const [],
    this.status = DebtStatus.open,
    this.closedAt,
    this.note,
  });

  final String id;
  final DebtKind kind;
  final String title;
  final String? contactId;

  /// Nombre del contacto al crear/editar la deuda: se sigue viendo aunque el
  /// contacto se borre después.
  final String? contactName;

  /// Lo prestado o el monto del gasto.
  final double amount;

  /// Cuándo se originó (llegó el préstamo / ocurrió el gasto).
  final DateTime date;

  /// Fecha máxima de pago, si la hay.
  final DateTime? dueDate;

  /// Dónde entró un préstamo; `null` en un gasto que debo.
  final PaymentMethod? method;

  /// Gasto ligado de un gasto que debo.
  final String? expenseId;
  final Installment? installment;
  final List<DebtPayment> payments;
  final DebtStatus status;
  final DateTime? closedAt;
  final String? note;

  bool get isOpen => status == DebtStatus.open;

  double get paid => Money.round(payments.fold(0.0, (s, p) => s + p.principal));

  /// Lo que falta pagar (nunca negativo).
  double get remaining {
    final left = Money.round(amount - paid);
    return left < 0 ? 0 : left;
  }

  double get progress => amount <= 0 ? 1 : (paid / amount).clamp(0.0, 1.0);

  /// Pasó la fecha máxima y sigue debiéndose algo.
  bool isOverdue(DateTime today) {
    final due = dueDate;
    if (due == null || !isOpen || remaining <= 0) return false;
    final day = DateTime(today.year, today.month, today.day);
    return DateTime(due.year, due.month, due.day).isBefore(day);
  }

  /// Lo abonado (total) dentro del mes `yyyy-MM`.
  double paidInMonth(String monthKey) => Money.round(
    payments
        .where((p) => _key(p.date) == monthKey)
        .fold(0.0, (s, p) => s + p.amount),
  );

  static String _key(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';

  Map<String, dynamic> toMap() => {
    'kind': kind.name,
    'title': title,
    'contactId': contactId,
    'contactName': contactName,
    'amount': amount,
    'date': Timestamp.fromDate(date),
    'dueDate': dueDate == null ? null : Timestamp.fromDate(dueDate!),
    'method': method?.name,
    'expenseId': expenseId,
    'installment': installment?.toMap(),
    'payments': payments.map((p) => p.toMap()).toList(),
    'status': status.name,
    'closedAt': closedAt == null ? null : Timestamp.fromDate(closedAt!),
    'note': note,
  };

  factory Debt.fromMap(String id, Map<String, dynamic> data) => Debt(
    id: id,
    kind: DebtKind.fromName(data['kind'] as String?),
    title: data['title'] as String? ?? '',
    contactId: data['contactId'] as String?,
    contactName: data['contactName'] as String?,
    amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
    date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
    dueDate: (data['dueDate'] as Timestamp?)?.toDate(),
    method: PaymentMethod.fromName(data['method'] as String?),
    expenseId: data['expenseId'] as String?,
    installment: data['installment'] == null
        ? null
        : Installment.fromMap(data['installment'] as Map<String, dynamic>),
    payments:
        (data['payments'] as List<dynamic>?)
            ?.map((p) => DebtPayment.fromMap(p as Map<String, dynamic>))
            .toList() ??
        const [],
    status: DebtStatus.fromName(data['status'] as String?),
    closedAt: (data['closedAt'] as Timestamp?)?.toDate(),
    note: data['note'] as String?,
  );

  /// Copia; los campos opcionales se vacían con `clearX: true`.
  Debt copyWith({
    String? id,
    String? title,
    String? contactId,
    String? contactName,
    bool clearContact = false,
    double? amount,
    DateTime? date,
    DateTime? dueDate,
    bool clearDueDate = false,
    PaymentMethod? method,
    Installment? installment,
    bool clearInstallment = false,
    List<DebtPayment>? payments,
    DebtStatus? status,
    DateTime? closedAt,
    bool clearClosedAt = false,
    String? note,
  }) => Debt(
    id: id ?? this.id,
    kind: kind,
    title: title ?? this.title,
    contactId: clearContact ? null : contactId ?? this.contactId,
    contactName: clearContact ? null : contactName ?? this.contactName,
    amount: amount ?? this.amount,
    date: date ?? this.date,
    dueDate: clearDueDate ? null : dueDate ?? this.dueDate,
    method: method ?? this.method,
    expenseId: expenseId,
    installment: clearInstallment ? null : installment ?? this.installment,
    payments: payments ?? this.payments,
    status: status ?? this.status,
    closedAt: clearClosedAt ? null : closedAt ?? this.closedAt,
    note: note ?? this.note,
  );
}

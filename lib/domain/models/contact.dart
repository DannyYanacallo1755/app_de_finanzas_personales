import 'ids.dart';

/// Qué es el contacto; solo cambia el ícono con que se muestra.
enum ContactKind {
  person('Persona'),
  bank('Banco'),
  card('Tarjeta');

  const ContactKind(this.label);

  final String label;

  static ContactKind fromName(String? name) =>
      values.asNameMap()[name] ?? ContactKind.person;
}

enum AccountType {
  savings('Ahorros'),
  checking('Corriente'),
  other('Otra');

  const AccountType(this.label);

  final String label;

  static AccountType fromName(String? name) =>
      values.asNameMap()[name] ?? AccountType.savings;
}

/// Una cuenta a la que se le puede pagar a un contacto.
class BankAccount {
  BankAccount({
    String? id,
    required this.bank,
    this.type = AccountType.savings,
    required this.number,
    this.holder,
    this.idNumber,
  }) : id = id ?? newId();

  final String id;
  final String bank;
  final AccountType type;
  final String number;

  /// Titular, si no es el mismo contacto.
  final String? holder;

  /// Cédula o RUC del titular.
  final String? idNumber;

  Map<String, dynamic> toMap() => {
    'id': id,
    'bank': bank,
    'type': type.name,
    'number': number,
    'holder': holder,
    'idNumber': idNumber,
  };

  factory BankAccount.fromMap(Map<String, dynamic> data) => BankAccount(
    id: data['id'] as String?,
    bank: data['bank'] as String? ?? '',
    type: AccountType.fromName(data['type'] as String?),
    number: data['number'] as String? ?? '',
    holder: data['holder'] as String?,
    idNumber: data['idNumber'] as String?,
  );
}

/// Persona o entidad a la que se le debe (un amigo, "Banco X", "Tarjeta
/// Visa"), con sus cuentas para pagarle.
class Contact {
  const Contact({
    required this.id,
    required this.name,
    this.kind = ContactKind.person,
    this.note,
    this.accounts = const [],
  });

  /// Vacío = aún no guardado (el repositorio le asigna uno).
  final String id;
  final String name;
  final ContactKind kind;
  final String? note;
  final List<BankAccount> accounts;

  Map<String, dynamic> toMap() => {
    'name': name,
    'kind': kind.name,
    'note': note,
    'accounts': accounts.map((a) => a.toMap()).toList(),
  };

  factory Contact.fromMap(String id, Map<String, dynamic> data) => Contact(
    id: id,
    name: data['name'] as String? ?? '',
    kind: ContactKind.fromName(data['kind'] as String?),
    note: data['note'] as String?,
    accounts:
        (data['accounts'] as List<dynamic>?)
            ?.map((a) => BankAccount.fromMap(a as Map<String, dynamic>))
            .toList() ??
        const [],
  );

  Contact copyWith({
    String? id,
    String? name,
    ContactKind? kind,
    String? note,
    List<BankAccount>? accounts,
  }) => Contact(
    id: id ?? this.id,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    note: note ?? this.note,
    accounts: accounts ?? this.accounts,
  );
}

/// Cómo se pagó un gasto.
enum PaymentMethod {
  cash('Efectivo'),
  bank('Banco');

  const PaymentMethod(this.label);

  final String label;

  static PaymentMethod? fromName(String? name) =>
      name == null ? null : values.asNameMap()[name];
}

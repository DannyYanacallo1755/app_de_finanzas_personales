/// Operaciones con importes en dólares guardados como `double`.
abstract final class Money {
  /// Redondea a centavos para evitar ruido de coma flotante (0.1 + 0.2).
  static double round(double value) => (value * 100).roundToDouble() / 100;

  /// `true` si el importe es menor que medio centavo.
  static bool isZero(double value) => value.abs() < 0.005;
}

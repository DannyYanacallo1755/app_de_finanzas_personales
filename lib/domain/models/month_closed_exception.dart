/// Se intentó modificar un mes ya cerrado: sus datos son de solo lectura.
class MonthClosedException implements Exception {
  const MonthClosedException(this.monthKey);

  final String monthKey;

  static const message = 'Ese mes está cerrado. No se puede modificar.';

  @override
  String toString() => 'MonthClosedException($monthKey)';
}

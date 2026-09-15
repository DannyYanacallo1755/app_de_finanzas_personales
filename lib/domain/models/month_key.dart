/// Utilidades para las claves de mes con formato `yyyy-MM`.
abstract final class MonthKey {
  static String of(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  static DateTime firstDay(String key) {
    final parts = key.split('-');
    return DateTime(int.parse(parts[0]), int.parse(parts[1]));
  }

  /// Primer instante del mes siguiente (límite exclusivo para consultas).
  static DateTime endExclusive(String key) {
    final first = firstDay(key);
    return DateTime(first.year, first.month + 1);
  }

  static DateTime lastDay(String key) {
    final first = firstDay(key);
    return DateTime(first.year, first.month + 1, 0);
  }

  static String next(String key) => of(endExclusive(key));

  static String previous(String key) {
    final first = firstDay(key);
    return of(DateTime(first.year, first.month - 1));
  }
}

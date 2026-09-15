import 'package:contador/domain/models/category.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/payment_method.dart';

/// Criterios de búsqueda del historial. Inmutable.
class ExpenseFilter {
  const ExpenseFilter({
    this.query = '',
    this.categoryIds = const {},
    this.minAmount,
    this.maxAmount,
    this.paymentMethod,
  });

  static const empty = ExpenseFilter();

  /// Texto a buscar en la descripción o el nombre de la categoría.
  final String query;
  final Set<String> categoryIds;
  final double? minAmount;
  final double? maxAmount;
  final PaymentMethod? paymentMethod;

  bool get isActive => query.trim().isNotEmpty || extraCount > 0;

  /// Filtros aplicados además del texto (para el indicador del botón).
  int get extraCount =>
      (categoryIds.isNotEmpty ? 1 : 0) +
      (minAmount != null || maxAmount != null ? 1 : 0) +
      (paymentMethod != null ? 1 : 0);

  ExpenseFilter withQuery(String query) => ExpenseFilter(
        query: query,
        categoryIds: categoryIds,
        minAmount: minAmount,
        maxAmount: maxAmount,
        paymentMethod: paymentMethod,
      );

  bool matches(Expense expense) {
    final text = _normalize(query.trim());
    if (text.isNotEmpty) {
      final category = Category.findById(expense.categoryId);
      if (!_normalize('${expense.description} ${category.name}')
          .contains(text)) {
        return false;
      }
    }
    if (categoryIds.isNotEmpty && !categoryIds.contains(expense.categoryId)) {
      return false;
    }
    if (minAmount != null && expense.amount < minAmount!) return false;
    if (maxAmount != null && expense.amount > maxAmount!) return false;
    if (paymentMethod != null && expense.paymentMethod != paymentMethod) {
      return false;
    }
    return true;
  }

  List<Expense> apply(List<Expense> expenses) =>
      expenses.where(matches).toList();

  static const _accents = {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n',
  };

  /// Minúsculas y sin tildes, para que "cafe" encuentre "Café".
  static String _normalize(String text) {
    final buffer = StringBuffer();
    for (final char in text.toLowerCase().split('')) {
      buffer.write(_accents[char] ?? char);
    }
    return buffer.toString();
  }
}

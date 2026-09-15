import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/expense_filter.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:flutter_test/flutter_test.dart';

Expense _expense(
  String id,
  double amount, {
  String category = 'food',
  String description = '',
  PaymentMethod? method,
}) =>
    Expense(
      id: id,
      amount: amount,
      categoryId: category,
      description: description,
      date: DateTime(2026, 9, 1),
      paymentMethod: method,
    );

void main() {
  final coffee = _expense('coffee', 3.5,
      description: 'Café', method: PaymentMethod.cash);
  final fuel = _expense('fuel', 40,
      category: 'transport', description: 'Gasolina', method: PaymentMethod.bank);
  final rent = _expense('rent', 500, category: 'home', description: 'Arriendo');
  final all = [coffee, fuel, rent];

  List<String> ids(ExpenseFilter filter) =>
      filter.apply(all).map((e) => e.id).toList();

  test('empty filter keeps everything and is not active', () {
    expect(ids(ExpenseFilter.empty), ['coffee', 'fuel', 'rent']);
    expect(ExpenseFilter.empty.isActive, isFalse);
  });

  test('query ignores case and accents', () {
    expect(ids(const ExpenseFilter(query: 'CAFE')), ['coffee']);
  });

  test('query also matches the category name', () {
    expect(ids(const ExpenseFilter(query: 'hogar')), ['rent']);
  });

  test('filters by categories', () {
    expect(ids(const ExpenseFilter(categoryIds: {'transport', 'home'})),
        ['fuel', 'rent']);
  });

  test('amount range is inclusive', () {
    expect(ids(const ExpenseFilter(minAmount: 3.5, maxAmount: 40)),
        ['coffee', 'fuel']);
  });

  test('filters by payment method', () {
    expect(ids(const ExpenseFilter(paymentMethod: PaymentMethod.bank)),
        ['fuel']);
  });

  test('extraCount counts non-text filters and withQuery keeps them', () {
    const filter = ExpenseFilter(
      categoryIds: {'food'},
      minAmount: 1,
      maxAmount: 10,
      paymentMethod: PaymentMethod.cash,
    );

    final searched = filter.withQuery('café');

    expect(filter.extraCount, 3);
    expect(searched.extraCount, 3);
    expect(searched.isActive, isTrue);
    expect(searched.apply(all).single.id, 'coffee');
  });
}

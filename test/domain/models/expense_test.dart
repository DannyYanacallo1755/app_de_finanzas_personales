import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Expense', () {
    test('toMap/fromMap keeps payment method and recurring id', () {
      final original = Expense(
        id: 'x',
        amount: 12.5,
        categoryId: 'food',
        description: 'Café',
        date: DateTime(2026, 9, 3, 8, 30),
        paymentMethod: PaymentMethod.cash,
        recurringId: 'r1',
      );

      final restored = Expense.fromMap('x', original.toMap());

      expect(restored.paymentMethod, PaymentMethod.cash);
      expect(restored.recurringId, 'r1');
      expect(restored.date, DateTime(2026, 9, 3, 8, 30));
    });

    test('fromMap reads expenses saved before these fields existed', () {
      final legacy = Expense.fromMap('y', {
        'amount': 3,
        'categoryId': 'food',
        'description': '',
        'date': Expense(
          id: '',
          amount: 0,
          categoryId: '',
          description: '',
          date: DateTime(2026, 1, 1),
        ).toMap()['date'],
      });

      expect(legacy.paymentMethod, isNull);
      expect(legacy.recurringId, isNull);
    });

    test('unknown payment method names are ignored', () {
      expect(PaymentMethod.fromName('crypto'), isNull);
      expect(PaymentMethod.fromName('bank'), PaymentMethod.bank);
    });

    test('copyWith keeps payment method and recurring id', () {
      final expense = Expense(
        id: 'x',
        amount: 10,
        categoryId: 'home',
        description: '',
        date: DateTime(2026, 9, 1),
        paymentMethod: PaymentMethod.bank,
        recurringId: 'r2',
      );

      final copy = expense.copyWith(amount: 20);

      expect(copy.amount, 20);
      expect(copy.paymentMethod, PaymentMethod.bank);
      expect(copy.recurringId, 'r2');
    });
  });
}

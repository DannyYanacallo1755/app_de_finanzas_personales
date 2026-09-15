import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const rent = RecurringExpense(
    id: 'r1',
    amount: 500,
    categoryId: 'home',
    description: 'Arriendo',
    dayOfMonth: 31,
    paymentMethod: PaymentMethod.bank,
    startMonth: '2026-09',
    lastGeneratedMonth: '2026-09',
  );

  group('firstMonthFor', () {
    test('uses this month when the day has not passed', () {
      expect(RecurringExpense.firstMonthFor(20, DateTime(2026, 9, 15)),
          '2026-09');
    });

    test('counts today as not passed', () {
      expect(RecurringExpense.firstMonthFor(15, DateTime(2026, 9, 15)),
          '2026-09');
    });

    test('moves to next month when the day already passed', () {
      expect(RecurringExpense.firstMonthFor(5, DateTime(2026, 12, 15)),
          '2027-01');
    });
  });

  test('toMap/fromMap round trip', () {
    final restored = RecurringExpense.fromMap('r1', rent.toMap());

    expect(restored.amount, 500);
    expect(restored.dayOfMonth, 31);
    expect(restored.paymentMethod, PaymentMethod.bank);
    expect(restored.startMonth, '2026-09');
    expect(restored.lastGeneratedMonth, '2026-09');
    expect(restored.active, isTrue);
  });

  test('appliesTo respects pause and start month', () {
    expect(rent.appliesTo('2026-08'), isFalse);
    expect(rent.appliesTo('2026-10'), isTrue);
    expect(rent.copyWith(active: false).appliesTo('2026-10'), isFalse);
  });

  test('isGeneratedFor compares months', () {
    expect(rent.isGeneratedFor('2026-09'), isTrue);
    expect(rent.isGeneratedFor('2026-10'), isFalse);
  });

  test('dateIn uses the last day in shorter months', () {
    expect(rent.dateIn('2027-02'), DateTime(2027, 2, 28, 9));
    expect(rent.dateIn('2026-10'), DateTime(2026, 10, 31, 9));
  });

  group('one-time', () {
    final dentist = RecurringExpense(
      id: 'r2',
      amount: 80,
      categoryId: 'health',
      description: 'Dentista',
      dayOfMonth: 12,
      onDate: DateTime(2026, 11, 12),
    );

    test('round trip keeps onDate', () {
      final restored = RecurringExpense.fromMap('r2', dentist.toMap());

      expect(restored.onDate, DateTime(2026, 11, 12));
      expect(restored.isOneTime, isTrue);
      expect(restored.draft.onDate, DateTime(2026, 11, 12));
      expect(RecurringExpense.fromDraft(restored.draft).onDate,
          DateTime(2026, 11, 12));
      expect(restored.copyWith(active: false).onDate, DateTime(2026, 11, 12));
    });

    test('document without onDate is monthly', () {
      final restored = RecurringExpense.fromMap('r1', {
        'amount': 500,
        'categoryId': 'home',
        'description': 'Arriendo',
        'dayOfMonth': 5,
      });

      expect(restored.onDate, isNull);
      expect(restored.isOneTime, isFalse);
      expect(rent.isOneTime, isFalse);
    });

    test('appliesTo only its own month', () {
      expect(dentist.appliesTo('2026-10'), isFalse);
      expect(dentist.appliesTo('2026-11'), isTrue);
      expect(dentist.appliesTo('2026-12'), isFalse);
      expect(dentist.copyWith(active: false).appliesTo('2026-11'), isFalse);
    });

    test('dateIn uses the exact date', () {
      expect(dentist.dateIn('2026-11'), DateTime(2026, 11, 12, 9));
    });
  });
}

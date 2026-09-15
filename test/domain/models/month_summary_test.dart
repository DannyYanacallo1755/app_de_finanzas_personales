import 'package:contador/domain/models/additional_income.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_summary.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:flutter_test/flutter_test.dart';

Expense _expense(double amount, {String category = 'food', int day = 5}) =>
    Expense(
      id: '$amount-$category-$day',
      amount: amount,
      categoryId: category,
      description: '',
      date: DateTime(2026, 8, day),
    );

void main() {
  group('MonthSummary', () {
    test('balance is carry over plus incomes minus spent', () {
      final summary = MonthSummary.from(
        monthKey: '2026-08',
        budget: MonthlyBudget(
          monthKey: '2026-08',
          income: 1000,
          additionalIncomes: [AdditionalIncome(label: 'Bono', amount: 200)],
          totalBudget: 800,
          carryOver: 100,
        ),
        expenses: [_expense(500), _expense(250, category: 'home')],
      );

      expect(summary.available, 1300);
      expect(summary.totalSpent, 750);
      expect(summary.balance, 550);
    });

    test('negative carry over reduces the balance', () {
      final summary = MonthSummary.from(
        monthKey: '2026-08',
        budget: MonthlyBudget(
          monthKey: '2026-08',
          income: 500,
          totalBudget: 0,
          carryOver: -50,
        ),
        expenses: [_expense(500)],
      );

      expect(summary.balance, -50);
    });

    test('month without budget has a negative balance equal to spent', () {
      final summary = MonthSummary.from(
        monthKey: '2026-08',
        budget: null,
        expenses: [_expense(40)],
      );

      expect(summary.balance, -40);
      expect(summary.isOverBudget, isFalse);
    });

    test('rounds cents so balances do not show floating point noise', () {
      final summary = MonthSummary.from(
        monthKey: '2026-08',
        budget: MonthlyBudget(monthKey: '2026-08', income: 0.3, totalBudget: 0),
        expenses: [_expense(0.1), _expense(0.2, day: 6)],
      );

      expect(summary.balance, 0);
    });

    test('topCategories is sorted by amount and flags over budget', () {
      final summary = MonthSummary.from(
        monthKey: '2026-08',
        budget: MonthlyBudget(monthKey: '2026-08', totalBudget: 100),
        expenses: [
          _expense(30, category: 'home'),
          _expense(60, category: 'food'),
          _expense(20, category: 'home', day: 7),
        ],
      );

      expect(summary.topCategories.map((e) => e.key), ['food', 'home']);
      expect(summary.spentByCategory['home'], 50);
      expect(summary.isOverBudget, isTrue);
      expect(summary.expenseCount, 3);
    });

    test('spentByMethod only counts expenses with a method', () {
      Expense paid(String id, double amount, PaymentMethod? method) => Expense(
            id: id,
            amount: amount,
            categoryId: 'food',
            description: '',
            date: DateTime(2026, 8, 1),
            paymentMethod: method,
          );

      final summary = MonthSummary.from(
        monthKey: '2026-08',
        budget: null,
        expenses: [
          paid('a', 10, PaymentMethod.cash),
          paid('b', 5.5, PaymentMethod.cash),
          paid('c', 20, PaymentMethod.bank),
          paid('d', 99, null),
        ],
      );

      expect(summary.spentByMethod,
          {PaymentMethod.cash: 15.5, PaymentMethod.bank: 20});
    });
  });
}

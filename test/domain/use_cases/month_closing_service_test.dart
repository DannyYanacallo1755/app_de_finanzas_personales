import 'package:contador/domain/models/additional_income.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/debt_movement.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/in_memory_repositories.dart';

Expense _expense(double amount, DateTime date) => Expense(
  id: '',
  amount: amount,
  categoryId: 'food',
  description: '',
  date: date,
);

/// Registra cada llamada a `saveBudgets`.
class _RecordingBudgetRepository extends InMemoryBudgetRepository {
  final List<List<String>> saveBudgetsCalls = [];

  @override
  Future<void> saveBudgets(List<MonthlyBudget> list) {
    saveBudgetsCalls.add([for (final b in list) b.monthKey]);
    return super.saveBudgets(list);
  }
}

void main() {
  late InMemoryBudgetRepository budgets;
  late InMemoryExpenseRepository expenses;
  late MonthClosingService service;

  setUp(() {
    budgets = InMemoryBudgetRepository();
    expenses = InMemoryExpenseRepository();
    service = MonthClosingService(
      budgets: budgets,
      expenses: expenses,
      clock: () => DateTime(2026, 9, 1, 8),
    );
  });

  group('oldestUnclosedMonthBefore', () {
    test('returns the oldest open month before the current one', () async {
      budgets.budgets['2026-06'] = MonthlyBudget(
        monthKey: '2026-06',
        totalBudget: 0,
        closed: true,
      );
      budgets.budgets['2026-07'] = MonthlyBudget(
        monthKey: '2026-07',
        totalBudget: 0,
      );
      budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08',
        totalBudget: 0,
      );
      budgets.budgets['2026-09'] = MonthlyBudget(
        monthKey: '2026-09',
        totalBudget: 0,
      );

      expect(await service.oldestUnclosedMonthBefore('2026-09'), '2026-07');
    });

    test('skips months whose close was dismissed', () async {
      budgets.budgets['2026-07'] = MonthlyBudget(
        monthKey: '2026-07',
        totalBudget: 0,
        closeDismissed: true,
      );
      budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08',
        totalBudget: 0,
      );

      expect(await service.oldestUnclosedMonthBefore('2026-09'), '2026-08');
    });

    test('dismissClose marks the month and keeps it open', () async {
      budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08',
        income: 1000,
        totalBudget: 0,
      );

      await service.dismissClose('2026-08');

      expect(budgets.budgets['2026-08']!.closeDismissed, isTrue);
      expect(budgets.budgets['2026-08']!.closed, isFalse);
      expect(budgets.budgets['2026-08']!.income, 1000);
      expect(await service.oldestUnclosedMonthBefore('2026-09'), isNull);
    });

    test('dismissClose creates the month if it was never configured', () async {
      await service.dismissClose('2026-08');

      expect(budgets.budgets['2026-08']!.closeDismissed, isTrue);
    });

    test('returns null when every previous month is closed', () async {
      budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08',
        totalBudget: 0,
        closed: true,
      );

      expect(await service.oldestUnclosedMonthBefore('2026-09'), isNull);
    });
  });

  group('closeMonth', () {
    test('closeMonth saves the closed month and next month together', () async {
      final recording = _RecordingBudgetRepository();
      final closing = MonthClosingService(
        budgets: recording,
        expenses: expenses,
        clock: () => DateTime(2026, 9, 1, 8),
      );
      recording.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08',
        income: 1000,
        totalBudget: 0,
      );

      await closing.closeMonth('2026-08', copyConfig: true);

      expect(
        recording.saveBudgetsCalls,
        contains(unorderedEquals(['2026-08', '2026-09'])),
      );
      expect(recording.budgets['2026-08']!.closed, isTrue);
      expect(recording.budgets['2026-09']!.carryOver, 1000);
    });

    test('closes the month and copies config with positive balance', () async {
      budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08',
        income: 1000,
        additionalIncomes: [AdditionalIncome(label: 'Bono', amount: 200)],
        totalBudget: 800,
        useCategoryBudgets: true,
        categoryBudgets: {'food': 300},
      );
      await expenses.add(_expense(750, DateTime(2026, 8, 12)));

      final summary = await service.closeMonth('2026-08', copyConfig: true);

      expect(summary.balance, 450);
      final august = budgets.budgets['2026-08']!;
      expect(august.closed, isTrue);
      expect(august.closedAt, DateTime(2026, 9, 1, 8));
      expect(august.closingBalance, 450);
      final september = budgets.budgets['2026-09']!;
      expect(september.carryOver, 450);
      expect(september.carryOverFrom, '2026-08');
      expect(september.income, 1000);
      expect(september.totalBudget, 800);
      expect(september.categoryBudgets, {'food': 300});
      expect(september.additionalIncomes, isEmpty);
      expect(september.closed, isFalse);
    });

    test('starts from scratch and carries a negative balance', () async {
      budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08',
        income: 500,
        totalBudget: 400,
      );
      await expenses.add(_expense(550, DateTime(2026, 8, 20)));

      await service.closeMonth('2026-08', copyConfig: false);

      final september = budgets.budgets['2026-09']!;
      expect(september.carryOver, -50);
      expect(september.income, 0);
      expect(september.totalBudget, 0);
    });

    test('keeps the config of a next month that already exists', () async {
      budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08',
        income: 1000,
        totalBudget: 0,
      );
      budgets.budgets['2026-09'] = MonthlyBudget(
        monthKey: '2026-09',
        income: 1500,
        totalBudget: 900,
      );
      await expenses.add(_expense(550, DateTime(2026, 8, 3)));

      await service.closeMonth('2026-08', copyConfig: false);

      final september = budgets.budgets['2026-09']!;
      expect(september.income, 1500);
      expect(september.totalBudget, 900);
      expect(september.carryOver, 450);
    });

    test('balance accumulates the carry over received', () async {
      budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08',
        income: 1000,
        totalBudget: 0,
        carryOver: 100,
      );
      await expenses.add(_expense(750, DateTime(2026, 8, 3)));

      await service.closeMonth('2026-08', copyConfig: true);

      expect(budgets.budgets['2026-09']!.carryOver, 350);
    });

    test('refreshes a later month that was already closed', () async {
      budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08',
        income: 1000,
        totalBudget: 0,
      );
      budgets.budgets['2026-09'] = MonthlyBudget(
        monthKey: '2026-09',
        income: 1000,
        totalBudget: 0,
        closed: true,
        closingBalance: 1000,
        carryOverFrom: '2026-08',
      );
      budgets.budgets['2026-10'] = MonthlyBudget(
        monthKey: '2026-10',
        totalBudget: 0,
        carryOver: 1000,
        carryOverFrom: '2026-09',
      );
      await expenses.add(_expense(200, DateTime(2026, 8, 5)));

      await service.closeMonth('2026-08', copyConfig: false);

      expect(budgets.budgets['2026-09']!.carryOver, 800);
      expect(budgets.budgets['2026-09']!.closingBalance, 1800);
      expect(budgets.budgets['2026-10']!.carryOver, 1800);
    });
  });

  group('propagateFrom', () {
    test('updates the next month after editing a closed month', () async {
      budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08',
        income: 1000,
        totalBudget: 0,
      );
      await expenses.add(_expense(550, DateTime(2026, 8, 3)));
      await service.closeMonth('2026-08', copyConfig: true);

      await expenses.add(_expense(50, DateTime(2026, 8, 30)));
      await service.propagateFrom('2026-08');

      expect(budgets.budgets['2026-08']!.closingBalance, 400);
      expect(budgets.budgets['2026-09']!.carryOver, 400);
    });

    test('chains through consecutive closed months', () async {
      budgets.budgets['2026-07'] = MonthlyBudget(
        monthKey: '2026-07',
        income: 1000,
        totalBudget: 0,
      );
      budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08',
        income: 1000,
        totalBudget: 0,
      );
      await expenses.add(_expense(750, DateTime(2026, 8, 3)));
      await service.closeMonth('2026-07', copyConfig: false);
      await service.closeMonth('2026-08', copyConfig: false);
      expect(budgets.budgets['2026-09']!.carryOver, 1250);

      await expenses.add(_expense(100, DateTime(2026, 7, 15)));
      await service.propagateFrom('2026-07');

      expect(budgets.budgets['2026-08']!.carryOver, 900);
      expect(budgets.budgets['2026-08']!.closingBalance, 1150);
      expect(budgets.budgets['2026-09']!.carryOver, 1150);
    });

    test('does nothing for an open month', () async {
      budgets.budgets['2026-09'] = MonthlyBudget(
        monthKey: '2026-09',
        income: 1000,
        totalBudget: 0,
      );

      await service.propagateFrom('2026-09');

      expect(budgets.saveCount, 0);
    });
  });

  test(
    'closing copies the config onto a next month that only has movements',
    () async {
      final budgets = InMemoryBudgetRepository();
      final expenses = InMemoryExpenseRepository();
      final service = MonthClosingService(budgets: budgets, expenses: expenses);
      budgets.budgets['2026-11'] = MonthlyBudget(
        monthKey: '2026-11',
        income: 1000,
        totalBudget: 700,
      );
      budgets.budgets['2026-12'] = MonthlyBudget(
        monthKey: '2026-12',
        totalBudget: 0,
        debtMovements: [
          DebtMovement(
            debtId: 'd1',
            amount: -50,
            method: PaymentMethod.bank,
            date: DateTime(2026, 12, 2),
            label: 'Abono',
          ),
        ],
      );

      await service.closeMonth('2026-11', copyConfig: true);

      final dec = budgets.budgets['2026-12']!;
      expect(dec.income, 1000);
      expect(dec.totalBudget, 700);
      expect(dec.debtMovements, hasLength(1));
      expect(dec.carryOver, 1000);
    },
  );
}

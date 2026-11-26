import 'dart:async';

import 'package:contador/domain/models/additional_income.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/money_transfer.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/in_memory_repositories.dart';

/// Permite retrasar la lectura de un mes para simular una red lenta.
class _GatedBudgetRepository extends InMemoryBudgetRepository {
  final Map<String, Completer<void>> gates = {};

  @override
  Future<MonthlyBudget?> getBudget(String monthKey) async {
    await gates[monthKey]?.future;
    return super.getBudget(monthKey);
  }
}

Expense _expense(double amount, DateTime date) => Expense(
  id: '',
  amount: amount,
  categoryId: 'food',
  description: '',
  date: date,
);

void main() {
  late _GatedBudgetRepository budgets;
  late InMemoryExpenseRepository expenses;
  late AppProvider app;

  setUp(() {
    budgets = _GatedBudgetRepository();
    expenses = InMemoryExpenseRepository();
    DateTime clock() => DateTime(2026, 9, 10);
    app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(
        budgets: budgets,
        expenses: expenses,
        clock: clock,
      ),
      clock: clock,
    );
  });

  tearDown(() => app.dispose());

  Future<void> start() async {
    await app.init();
    await pumpEventQueue();
  }

  test('balance includes the carry over of the month', () async {
    budgets.budgets['2026-09'] = MonthlyBudget(
      monthKey: '2026-09',
      income: 1000,
      totalBudget: 0,
      carryOver: 450,
    );
    await expenses.add(_expense(200, DateTime(2026, 9, 3)));

    await start();

    expect(app.loading, isFalse);
    expect(app.carryOver, 450);
    expect(app.available, 1450);
    expect(app.balance, 1250);
  });

  test('switching months quickly keeps the last selected month', () async {
    budgets.budgets['2026-08'] = MonthlyBudget(
      monthKey: '2026-08',
      totalBudget: 800,
    );
    budgets.budgets['2026-07'] = MonthlyBudget(
      monthKey: '2026-07',
      totalBudget: 700,
    );
    await start();

    budgets.gates['2026-08'] = Completer<void>();
    final slow = app.changeMonth(DateTime(2026, 8));
    await app.changeMonth(DateTime(2026, 7));
    budgets.gates['2026-08']!.complete();
    await slow;
    await pumpEventQueue();

    expect(app.monthKey, '2026-07');
    expect(app.budget?.totalBudget, 700);
  });

  test('activeFortnight only exists for the current month', () async {
    await start();
    expect(app.activeFortnight, 1);

    await app.changeMonth(DateTime(2026, 8));

    expect(app.activeFortnight, isNull);
  });

  test('detects and closes the pending previous month', () async {
    budgets.budgets['2026-08'] = MonthlyBudget(
      monthKey: '2026-08',
      income: 1000,
      totalBudget: 0,
    );
    await expenses.add(_expense(600, DateTime(2026, 8, 20)));
    await start();
    expect(app.pendingCloseMonthKey, '2026-08');

    await app.closeMonth('2026-08', copyConfig: true);

    expect(app.pendingCloseMonthKey, isNull);
    expect(app.carryOver, 400);
    expect(app.income, 1000);
  });

  test('dismissing the close stops proposing it without closing', () async {
    budgets.budgets['2026-08'] = MonthlyBudget(
      monthKey: '2026-08',
      income: 1000,
      totalBudget: 0,
    );
    await start();
    expect(app.pendingCloseMonthKey, '2026-08');

    await app.dismissMonthClose('2026-08');

    expect(app.pendingCloseMonthKey, isNull);
    expect(budgets.budgets['2026-08']!.closed, isFalse);
    expect(budgets.budgets['2026-08']!.closeDismissed, isTrue);
    expect(app.carryOver, 0);
  });

  test('after closing, editing that month is rejected and the carry over '
      'stays', () async {
    budgets.budgets['2026-08'] = MonthlyBudget(
      monthKey: '2026-08',
      income: 1000,
      totalBudget: 0,
    );
    await expenses.add(_expense(600, DateTime(2026, 8, 20)));
    await start();
    await app.closeMonth('2026-08', copyConfig: true);

    final august = expenses.all.single;
    await expectLater(
      app.updateExpense(august, august.copyWith(amount: 700)),
      throwsA(isA<MonthClosedException>()),
    );
    await expectLater(
      app.addAdditionalIncome(
        '2026-08',
        AdditionalIncome(label: 'Reembolso', amount: 25),
      ),
      throwsA(isA<MonthClosedException>()),
    );

    expect(expenses.all.single.amount, 600);
    expect(app.carryOver, 400);
  });

  test('saving the budget config keeps the carry over', () async {
    budgets.budgets['2026-09'] = MonthlyBudget(
      monthKey: '2026-09',
      income: 1000,
      totalBudget: 800,
      carryOver: 450,
      carryOverFrom: '2026-08',
    );
    await start();

    await app.saveBudgetConfig(
      MonthlyBudget(monthKey: '2026-09', income: 2000, totalBudget: 900),
    );

    expect(app.budget?.income, 2000);
    expect(app.carryOver, 450);
  });

  test('remainingByMethod subtracts what was paid with each method', () async {
    budgets.budgets['2026-09'] = MonthlyBudget(
      monthKey: '2026-09',
      income: 1000,
      incomeCash: 300,
      incomeBank: 700,
      splitIncome: true,
      totalBudget: 0,
    );
    await expenses.add(
      Expense(
        id: '',
        amount: 50,
        categoryId: 'food',
        description: '',
        date: DateTime(2026, 9, 2),
        paymentMethod: PaymentMethod.cash,
      ),
    );
    await expenses.add(
      Expense(
        id: '',
        amount: 200,
        categoryId: 'home',
        description: '',
        date: DateTime(2026, 9, 3),
        paymentMethod: PaymentMethod.bank,
      ),
    );

    await start();

    expect(app.remainingByMethod(PaymentMethod.cash), 250);
    expect(app.remainingByMethod(PaymentMethod.bank), 500);
  });

  test(
    'incomes with a method and transfers move cash and bank balances',
    () async {
      budgets.budgets['2026-09'] = MonthlyBudget(
        monthKey: '2026-09',
        income: 400,
        incomeCash: 0,
        incomeBank: 400,
        splitIncome: true,
        totalBudget: 0,
      );
      await start();
      expect(app.remainingByMethod(PaymentMethod.bank), 400);

      await app.addAdditionalIncome(
        '2026-09',
        AdditionalIncome(
          id: 'q',
          label: 'Quincena',
          amount: 200,
          method: PaymentMethod.bank,
        ),
      );
      await app.addTransfer(
        '2026-09',
        MoneyTransfer(
          id: 't',
          amount: 20,
          from: PaymentMethod.bank,
          to: PaymentMethod.cash,
          date: DateTime(2026, 9, 16),
        ),
      );

      expect(app.totalIncome, 600);
      expect(app.balance, 600);
      expect(app.remainingByMethod(PaymentMethod.bank), 580);
      expect(app.remainingByMethod(PaymentMethod.cash), 20);
      expect(app.transfers.single.label, 'Retiro');

      await app.removeTransfer('2026-09', 't');
      await app.removeAdditionalIncome('2026-09', 'q');

      expect(app.remainingByMethod(PaymentMethod.bank), 400);
      expect(app.remainingByMethod(PaymentMethod.cash), 0);
      expect(app.totalIncome, 400);
    },
  );

  test(
    'hasMethodBreakdown turns on with a transfer even without split',
    () async {
      budgets.budgets['2026-09'] = MonthlyBudget(
        monthKey: '2026-09',
        income: 400,
        totalBudget: 0,
      );
      await start();
      expect(app.hasMethodBreakdown, isFalse);

      await app.addTransfer(
        '2026-09',
        MoneyTransfer(
          amount: 20,
          from: PaymentMethod.bank,
          to: PaymentMethod.cash,
          date: DateTime(2026, 9, 16),
        ),
      );

      expect(app.hasMethodBreakdown, isTrue);
      expect(app.remainingByMethod(PaymentMethod.cash), 20);
      expect(app.remainingByMethod(PaymentMethod.bank), -20);
    },
  );
  group('closed months are read-only', () {
    void closeAugust() {
      budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08',
        income: 1000,
        totalBudget: 0,
        closed: true,
        closingBalance: 1000,
      );
    }

    test(
      'addExpense into a closed month throws MonthClosedException',
      () async {
        closeAugust();
        await start();

        await expectLater(
          app.addExpense(_expense(50, DateTime(2026, 8, 20))),
          throwsA(isA<MonthClosedException>()),
        );
        expect(expenses.all, isEmpty);
      },
    );

    test(
      'updateExpense moving an expense into a closed month throws',
      () async {
        closeAugust();
        await start();
        await app.addExpense(_expense(50, DateTime(2026, 9, 2)));
        final stored = expenses.all.single;

        await expectLater(
          app.updateExpense(
            stored,
            Expense(
              id: stored.id,
              amount: 50,
              categoryId: 'food',
              description: '',
              date: DateTime(2026, 8, 20),
            ),
          ),
          throwsA(isA<MonthClosedException>()),
        );
        expect(expenses.all.single.date, DateTime(2026, 9, 2));
      },
    );

    test('deleteExpense of a closed month throws', () async {
      await expenses.add(_expense(50, DateTime(2026, 8, 20)));
      closeAugust();
      await start();

      await expectLater(
        app.deleteExpense(expenses.all.single),
        throwsA(isA<MonthClosedException>()),
      );
      expect(expenses.all, hasLength(1));
    });

    test('saveBudgetConfig on a closed month throws', () async {
      closeAugust();
      await start();

      await expectLater(
        app.saveBudgetConfig(
          MonthlyBudget(monthKey: '2026-08', income: 5, totalBudget: 0),
        ),
        throwsA(isA<MonthClosedException>()),
      );
      expect(budgets.budgets['2026-08']!.income, 1000);
    });

    test('a past month that is still open stays editable', () async {
      budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08',
        income: 1000,
        totalBudget: 0,
      );
      await start();

      await app.addExpense(_expense(50, DateTime(2026, 8, 20)));
      expect(expenses.all, hasLength(1));
    });

    test('a month without budget is editable', () async {
      await start();
      await app.addExpense(_expense(50, DateTime(2026, 7, 20)));
      expect(expenses.all, hasLength(1));
    });

    test('isReadOnly is true only while viewing a closed month', () async {
      closeAugust();
      await start();
      expect(app.isReadOnly, isFalse);

      await app.changeMonth(DateTime(2026, 8));
      await pumpEventQueue();
      expect(app.isReadOnly, isTrue);
    });
  });
}

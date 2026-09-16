import 'dart:async';

import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:contador/domain/use_cases/expected_expense_service.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/in_memory_repositories.dart';

RecurringExpense _item(String id, String description, double amount, int day) =>
    RecurringExpense(
      id: id,
      amount: amount,
      categoryId: 'home',
      description: description,
      dayOfMonth: day,
      startMonth: '2026-09',
    );

class _ThrowingRecurringRepository extends InMemoryRecurringExpenseRepository {
  @override
  Future<List<RecurringExpense>> getAll() async => throw StateError('offline');
}

class _NeverRecurringRepository extends InMemoryRecurringExpenseRepository {
  final Completer<void> gate = Completer<void>();

  @override
  Future<List<RecurringExpense>> getAll() async {
    await gate.future;
    return super.getAll();
  }
}

/// Presupuestos cuyas lecturas pueden fallar o quedarse esperando a la red.
class _SwitchableBudgetRepository extends InMemoryBudgetRepository {
  Object? failReadsWith;
  Completer<void>? readGate;

  @override
  Future<MonthlyBudget?> getBudget(String monthKey) async {
    final failure = failReadsWith;
    if (failure != null) throw failure;
    final gate = readGate;
    if (gate != null) await gate.future;
    return super.getBudget(monthKey);
  }
}

void main() {
  late _SwitchableBudgetRepository budgets;
  late InMemoryExpenseRepository expenses;
  late InMemoryRecurringExpenseRepository recurring;
  late AppProvider app;

  setUp(() {
    budgets = _SwitchableBudgetRepository();
    expenses = InMemoryExpenseRepository();
    recurring = InMemoryRecurringExpenseRepository();
    DateTime clock() => DateTime(2026, 9, 10);
    app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(
        budgets: budgets,
        expenses: expenses,
        clock: clock,
      ),
      expected: ExpectedExpenseService(
        recurring: recurring,
        expenses: expenses,
      ),
      clock: clock,
    );
    budgets.budgets['2026-09'] = MonthlyBudget(
      monthKey: '2026-09',
      income: 1000,
      totalBudget: 0,
    );
    recurring.items['r1'] = _item('r1', 'Arriendo', 500, 5);
    recurring.items['r2'] = _item('r2', 'Internet', 30, 20);
  });

  tearDown(() => app.dispose());

  test('init does not register expenses even when items are due', () async {
    await app.init();
    await pumpEventQueue();

    expect(expenses.all, isEmpty);
    expect(app.balance, 1000);
    expect(recurring.items['r1']!.lastGeneratedMonth, isNull);
  });

  test(
    'expectedItems lists due and upcoming items of the current month',
    () async {
      await app.init();
      await pumpEventQueue();

      expect(app.expectedItems.map((e) => e.item.description), [
        'Arriendo',
        'Internet',
      ]);
      expect(app.dueExpected.single.item.description, 'Arriendo');
      expect(app.expectedPendingTotal, 530);
    },
  );

  test('expectedItems is empty on past months', () async {
    await app.init();
    await pumpEventQueue();

    await app.changeMonth(DateTime(2026, 8));

    expect(app.expectedItems, isEmpty);
    expect(app.dueExpected, isEmpty);
    expect(app.expectedPendingTotal, 0);
  });

  test('confirmExpected registers the confirmed amount', () async {
    await app.init();
    await pumpEventQueue();

    await app.confirmExpected(app.dueExpected.single, 480);
    await pumpEventQueue();

    expect(expenses.all.single.amount, 480);
    expect(expenses.all.single.id, 'rec_r1_2026-09');
    expect(app.balance, 520);
    expect(app.expectedItems.map((e) => e.item.id), ['r2']);
  });

  test('today is the provider clock', () {
    expect(app.today, DateTime(2026, 9, 10));
  });

  test(
    'confirmExpected on a previous-month entry updates that month',
    () async {
      recurring.items.remove('r2');
      recurring.items['r1'] = const RecurringExpense(
        id: 'r1',
        amount: 500,
        categoryId: 'home',
        description: 'Arriendo',
        dayOfMonth: 5,
        startMonth: '2026-08',
      );
      budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08',
        income: 1000,
        totalBudget: 0,
        closed: true,
        closingBalance: 1000,
      );
      budgets.budgets['2026-09'] = MonthlyBudget(
        monthKey: '2026-09',
        income: 1000,
        totalBudget: 0,
        carryOver: 1000,
        carryOverFrom: '2026-08',
      );
      await app.init();
      await pumpEventQueue();
      expect(app.balance, 2000);

      final overdue = app.expectedItems.firstWhere(
        (e) => e.monthKey == '2026-08',
      );
      await app.confirmExpected(overdue, 450);
      await pumpEventQueue();

      expect(expenses.all.single.id, 'rec_r1_2026-08');
      expect((await expenses.getMonth('2026-08')).single.amount, 450);
      expect(budgets.budgets['2026-08']!.closingBalance, 550);
      expect(app.balance, 1550);
      expect(app.expectedItems.map((e) => '${e.item.id}@${e.monthKey}'), [
        'r1@2026-09',
      ]);
    },
  );

  test('confirmExpected does not throw when propagation fails', () async {
    await app.init();
    await pumpEventQueue();
    budgets.failReadsWith = StateError('offline');

    await app.confirmExpected(app.dueExpected.single, 480);

    expect(expenses.all.single.amount, 480);
    expect(app.expectedItems.map((e) => e.item.id), ['r2']);
  });

  test(
    'confirmExpected removes the entry before propagation finishes',
    () async {
      await app.init();
      await pumpEventQueue();
      final gate = budgets.readGate = Completer<void>();

      var done = false;
      final pending = app
          .confirmExpected(app.dueExpected.single, 480)
          .whenComplete(() => done = true);
      await pumpEventQueue();

      expect(done, isFalse);
      expect(app.expectedItems.map((e) => e.item.id), ['r2']);

      gate.complete();
      await pending;
    },
  );

  test('skipExpected removes the item without an expense', () async {
    await app.init();
    await pumpEventQueue();

    await app.skipExpected(app.dueExpected.single);
    await pumpEventQueue();

    expect(expenses.all, isEmpty);
    expect(app.expectedItems.map((e) => e.item.id), ['r2']);
  });

  test('a partial payment keeps the entry with what was paid', () async {
    await app.init();
    await pumpEventQueue();

    await app.confirmExpected(app.dueExpected.single, 69, close: false);
    await pumpEventQueue();

    expect(expenses.all.single.amount, 69);
    expect(app.balance, 931);
    final entry = app.expectedItems.firstWhere((e) => e.item.id == 'r1');
    expect(entry.paid, 69);
    expect(entry.remaining, 431);
    expect(app.expectedPendingTotal, 461);
  });

  test('an upcoming item can be paid ahead of its date', () async {
    await app.init();
    await pumpEventQueue();
    final upcoming = app.expectedItems.firstWhere((e) => !e.isDue);

    await app.confirmExpected(upcoming, 30);
    await pumpEventQueue();

    expect(expenses.all.single.id, 'rec_r2_2026-09');
    expect(app.expectedItems.map((e) => e.item.id), ['r1']);
  });

  test('editing or deleting a linked expense updates what was paid', () async {
    await app.init();
    await pumpEventQueue();
    await app.confirmExpected(app.dueExpected.single, 69, close: false);
    await pumpEventQueue();
    final payment = expenses.all.single;

    await app.updateExpense(payment, payment.copyWith(amount: 80));
    await pumpEventQueue();
    expect(app.expectedItems.firstWhere((e) => e.item.id == 'r1').paid, 80);

    await app.deleteExpense(payment);
    await pumpEventQueue();
    expect(app.expectedItems.firstWhere((e) => e.item.id == 'r1').paid, 0);
  });

  test('reopenExpected brings a closed entry back', () async {
    await app.init();
    await pumpEventQueue();
    final entry = app.dueExpected.single;
    await app.skipExpected(entry);
    await pumpEventQueue();
    expect(app.expectedItems.map((e) => e.item.id), ['r2']);

    await app.reopenExpected(entry);
    await pumpEventQueue();

    expect(app.expectedItems.map((e) => e.item.id), ['r1', 'r2']);
  });

  test('refreshRecurring picks up newly created items', () async {
    await app.init();
    await pumpEventQueue();
    recurring.items['r3'] = _item('r3', 'Gimnasio', 25, 1);

    await app.refreshRecurring();

    expect(app.expectedItems.map((e) => e.item.description), [
      'Gimnasio',
      'Arriendo',
      'Internet',
    ]);
    expect(expenses.all, isEmpty);
  });

  group('init with a failing or slow recurring repository', () {
    AppProvider buildWith(InMemoryRecurringExpenseRepository repo) {
      DateTime clock() => DateTime(2026, 9, 10);
      final provider = AppProvider(
        budgets: budgets,
        expenses: expenses,
        closing: MonthClosingService(
          budgets: budgets,
          expenses: expenses,
          clock: clock,
        ),
        expected: ExpectedExpenseService(recurring: repo, expenses: expenses),
        clock: clock,
      );
      addTearDown(provider.dispose);
      return provider;
    }

    test(
      'init finishes loading even if loading expected items throws',
      () async {
        final provider = buildWith(_ThrowingRecurringRepository());

        await provider.init();
        await pumpEventQueue();

        expect(provider.loading, isFalse);
        expect(provider.budget?.income, 1000);
        expect(provider.expectedItems, isEmpty);
      },
    );

    test('init does not wait for expected items', () async {
      final provider = buildWith(_NeverRecurringRepository());

      await provider.init().timeout(const Duration(seconds: 1));
      await pumpEventQueue();

      expect(provider.loading, isFalse);
      expect(provider.budget?.income, 1000);
    });
  });
}

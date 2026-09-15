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

void main() {
  late InMemoryBudgetRepository budgets;
  late InMemoryExpenseRepository expenses;
  late InMemoryRecurringExpenseRepository recurring;
  late AppProvider app;

  setUp(() {
    budgets = InMemoryBudgetRepository();
    expenses = InMemoryExpenseRepository();
    recurring = InMemoryRecurringExpenseRepository();
    DateTime clock() => DateTime(2026, 9, 10);
    app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(
          budgets: budgets, expenses: expenses, clock: clock),
      expected:
          ExpectedExpenseService(recurring: recurring, expenses: expenses),
      clock: clock,
    );
    budgets.budgets['2026-09'] =
        MonthlyBudget(monthKey: '2026-09', income: 1000, totalBudget: 0);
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

  test('expectedItems lists due and upcoming items of the current month',
      () async {
    await app.init();
    await pumpEventQueue();

    expect(app.expectedItems.map((e) => e.item.description),
        ['Arriendo', 'Internet']);
    expect(app.dueExpected.single.item.description, 'Arriendo');
    expect(app.expectedPendingTotal, 530);
  });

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

  test('skipExpected removes the item without an expense', () async {
    await app.init();
    await pumpEventQueue();

    await app.skipExpected(app.dueExpected.single);
    await pumpEventQueue();

    expect(expenses.all, isEmpty);
    expect(app.expectedItems.map((e) => e.item.id), ['r2']);
  });

  test('refreshRecurring picks up newly created items', () async {
    await app.init();
    await pumpEventQueue();
    recurring.items['r3'] = _item('r3', 'Gimnasio', 25, 1);

    await app.refreshRecurring();

    expect(app.expectedItems.map((e) => e.item.description),
        ['Gimnasio', 'Arriendo', 'Internet']);
    expect(expenses.all, isEmpty);
  });

  group('init with a failing or slow recurring repository', () {
    AppProvider buildWith(InMemoryRecurringExpenseRepository repo) {
      DateTime clock() => DateTime(2026, 9, 10);
      final provider = AppProvider(
        budgets: budgets,
        expenses: expenses,
        closing: MonthClosingService(
            budgets: budgets, expenses: expenses, clock: clock),
        expected: ExpectedExpenseService(recurring: repo, expenses: expenses),
        clock: clock,
      );
      addTearDown(provider.dispose);
      return provider;
    }

    test('init finishes loading even if loading expected items throws',
        () async {
      final provider = buildWith(_ThrowingRecurringRepository());

      await provider.init();
      await pumpEventQueue();

      expect(provider.loading, isFalse);
      expect(provider.budget?.income, 1000);
      expect(provider.expectedItems, isEmpty);
    });

    test('init does not wait for expected items', () async {
      final provider = buildWith(_NeverRecurringRepository());

      await provider.init().timeout(const Duration(seconds: 1));
      await pumpEventQueue();

      expect(provider.loading, isFalse);
      expect(provider.budget?.income, 1000);
    });
  });
}

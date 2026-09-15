import 'dart:async';

import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/domain/use_cases/recurring_expense_generator.dart';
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
      recurring:
          RecurringExpenseGenerator(recurring: recurring, expenses: expenses),
      clock: clock,
    );
    budgets.budgets['2026-09'] =
        MonthlyBudget(monthKey: '2026-09', income: 1000, totalBudget: 0);
    recurring.items['r1'] = _item('r1', 'Arriendo', 500, 5);
    recurring.items['r2'] = _item('r2', 'Internet', 30, 20);
  });

  tearDown(() => app.dispose());

  test('init registers due recurring expenses and lists pending ones',
      () async {
    await app.init();
    await pumpEventQueue();

    expect(app.expenses.single.description, 'Arriendo');
    expect(app.balance, 500);
    expect(app.pendingRecurring.single.description, 'Internet');
    expect(app.pendingRecurringTotal, 30);
  });

  test('pending recurring expenses only show on the current month', () async {
    await app.init();

    await app.changeMonth(DateTime(2026, 8));

    expect(app.pendingRecurring, isEmpty);
    expect(app.pendingRecurringTotal, 0);
  });

  test('refreshRecurring picks up newly created items', () async {
    await app.init();
    recurring.items['r3'] = _item('r3', 'Gimnasio', 25, 1);

    await app.refreshRecurring();
    await pumpEventQueue();

    expect(app.expenses.map((e) => e.description),
        containsAll(['Arriendo', 'Gimnasio']));
  });

  group('init with a failing or slow recurring repository', () {
    AppProvider buildWith(InMemoryRecurringExpenseRepository repo) {
      DateTime clock() => DateTime(2026, 9, 10);
      final provider = AppProvider(
        budgets: budgets,
        expenses: expenses,
        closing: MonthClosingService(
            budgets: budgets, expenses: expenses, clock: clock),
        recurring: RecurringExpenseGenerator(recurring: repo, expenses: expenses),
        clock: clock,
      );
      addTearDown(provider.dispose);
      return provider;
    }

    test('init finishes loading even if recurring generation throws',
        () async {
      final provider = buildWith(_ThrowingRecurringRepository());

      await provider.init();
      await pumpEventQueue();

      expect(provider.loading, isFalse);
      expect(provider.budget?.income, 1000);
    });

    test('init does not wait for recurring generation', () async {
      final provider = buildWith(_NeverRecurringRepository());

      await provider.init().timeout(const Duration(seconds: 1));
      await pumpEventQueue();

      expect(provider.loading, isFalse);
      expect(provider.budget?.income, 1000);
    });
  });
}

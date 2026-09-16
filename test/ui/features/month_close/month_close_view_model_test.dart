import 'package:contador/domain/models/additional_income.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/features/month_close/view_models/month_close_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../fakes/in_memory_repositories.dart';

Expense _expense(double amount, DateTime date) => Expense(
      id: '',
      amount: amount,
      categoryId: 'food',
      description: '',
      date: date,
    );

class _FailingBudgetRepository extends InMemoryBudgetRepository {
  @override
  Future<MonthlyBudget?> getBudget(String monthKey) async =>
      throw StateError('offline');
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
    DateTime clock() => DateTime(2026, 9, 2);
    app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(
          budgets: budgets, expenses: expenses, clock: clock),
      clock: clock,
    );
    budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08', income: 1000, totalBudget: 800, carryOver: 100);
  });

  tearDown(() => app.dispose());

  MonthCloseViewModel build({DateTime Function()? clock}) {
    final vm = MonthCloseViewModel(
      monthKey: '2026-08',
      budgets: budgets,
      expenses: expenses,
      recurring: recurring,
      app: app,
      clock: clock,
    );
    addTearDown(vm.dispose);
    return vm;
  }

  test('load summarizes the month including the carry over', () async {
    await expenses.add(_expense(300, DateTime(2026, 8, 5)));
    final vm = build();

    await vm.load();
    await pumpEventQueue();

    expect(vm.loading, isFalse);
    expect(vm.summary.balance, 800);
    expect(vm.asksForConfig, isTrue);
  });

  test('does not ask for config when the next month already exists',
      () async {
    budgets.budgets['2026-09'] =
        MonthlyBudget(monthKey: '2026-09', totalBudget: 500);
    final vm = build();

    await vm.load();

    expect(vm.asksForConfig, isFalse);
  });

  test('summary follows expenses and incomes added before closing', () async {
    final vm = build();
    await vm.load();
    await pumpEventQueue();

    await app.addExpense(_expense(150, DateTime(2026, 8, 31, 12)));
    await vm.addIncome(AdditionalIncome(label: 'Reembolso', amount: 50));
    await pumpEventQueue();

    expect(vm.summary.balance, 1000);
    expect(vm.additionalIncomes.single.label, 'Reembolso');
  });

  test('confirmClose from scratch carries the balance to an empty month',
      () async {
    final vm = build();
    await vm.load();
    vm.setCopyConfig(false);

    expect(await vm.confirmClose(), isTrue);

    expect(budgets.budgets['2026-08']!.closed, isTrue);
    final september = budgets.budgets['2026-09']!;
    expect(september.carryOver, 1100);
    expect(september.income, 0);
    expect(vm.alreadyClosed, isFalse);
  });

  void addRecurringItems() {
    recurring.items['r1'] = const RecurringExpense(
        id: 'r1',
        amount: 500,
        categoryId: 'home',
        description: 'Arriendo',
        dayOfMonth: 5);
    recurring.items['r2'] = const RecurringExpense(
        id: 'r2',
        amount: 30,
        categoryId: 'services',
        description: 'Internet',
        dayOfMonth: 10,
        startMonth: '2026-10');
  }

  test('lists the recurring expenses that apply to the next month', () async {
    addRecurringItems();
    final vm = build(clock: () => DateTime(2026, 9, 2));

    await vm.load();

    expect(vm.upcomingRecurring.single.description, 'Arriendo');
  });

  test('does not list items already registered for the next month', () async {
    addRecurringItems();
    recurring.items['r1'] =
        recurring.items['r1']!.copyWith(lastGeneratedMonth: '2026-09');
    final vm = build(clock: () => DateTime(2026, 9, 2));

    await vm.load();

    expect(vm.upcomingRecurring, isEmpty);
  });

  test('does not list recurring expenses when the next month is in the past',
      () async {
    addRecurringItems();
    final vm = build(clock: () => DateTime(2026, 12, 1));

    await vm.load();

    expect(vm.upcomingRecurring, isEmpty);
  });

  test('load surfaces an error instead of spinning', () async {
    final vm = MonthCloseViewModel(
      monthKey: '2026-08',
      budgets: _FailingBudgetRepository(),
      expenses: expenses,
      recurring: recurring,
      app: app,
    );
    addTearDown(vm.dispose);

    await vm.load();
    await pumpEventQueue();

    expect(vm.loading, isFalse);
    expect(vm.error, isNotNull);
  });

  test('load does not subscribe after dispose', () async {
    final vm = MonthCloseViewModel(
      monthKey: '2026-08',
      budgets: budgets,
      expenses: expenses,
      recurring: recurring,
      app: app,
    );

    final future = vm.load();
    vm.dispose();
    await future;
    await pumpEventQueue();

    await app.addExpense(_expense(50, DateTime(2026, 8, 6)));
    await pumpEventQueue();

    expect(vm.loading, isTrue);
  });
}

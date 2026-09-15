import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:contador/domain/use_cases/expected_expense_service.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/features/home/views/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import '../../../fakes/in_memory_repositories.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  late InMemoryBudgetRepository budgets;
  late InMemoryExpenseRepository expenses;
  late InMemoryRecurringExpenseRepository recurring;

  Future<AppProvider> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(budgets: budgets, expenses: expenses),
      expected:
          ExpectedExpenseService(recurring: recurring, expenses: expenses),
    );
    addTearDown(app.dispose);
    await app.init();

    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<BudgetRepository>.value(value: budgets),
        Provider<ExpenseRepository>.value(value: expenses),
        Provider<RecurringExpenseRepository>.value(value: recurring),
        ChangeNotifierProvider<AppProvider>.value(value: app),
      ],
      child: const MaterialApp(home: HomeScreen()),
    ));
    await tester.pumpAndSettle();
    return app;
  }

  setUp(() {
    final key = MonthKey.of(DateTime.now());
    budgets = InMemoryBudgetRepository();
    expenses = InMemoryExpenseRepository();
    recurring = InMemoryRecurringExpenseRepository();
    budgets.budgets[key] =
        MonthlyBudget(monthKey: key, income: 900, totalBudget: 0);
    recurring.items['luz'] = RecurringExpense(
      id: 'luz',
      amount: 25,
      categoryId: 'services',
      description: 'Luz',
      dayOfMonth: 1,
      startMonth: key,
    );
  });

  testWidgets('registers a due expected expense with the confirmed amount',
      (tester) async {
    await pumpHome(tester);

    expect(find.text('Por pagar'), findsOneWidget);
    await tester.tap(find.byKey(const Key('expected-register-luz')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('expected-amount')), '31.40');
    await tester.tap(find.byKey(const Key('expected-confirm')));
    await tester.pumpAndSettle();

    expect(expenses.all.single.amount, 31.4);
    expect(find.text('Por pagar'), findsNothing);
  });

  testWidgets('skipping removes the item without registering', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.byKey(const Key('expected-register-luz')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Omitir este mes'));
    await tester.pumpAndSettle();

    expect(expenses.all, isEmpty);
    expect(find.text('Por pagar'), findsNothing);
  });

  testWidgets('rejects a zero amount', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.byKey(const Key('expected-register-luz')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('expected-amount')), '0');
    await tester.tap(find.byKey(const Key('expected-confirm')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('expected-amount')), findsOneWidget);
    expect(expenses.all, isEmpty);
  });

  testWidgets('shows nothing without expected items', (tester) async {
    recurring.items.clear();
    await pumpHome(tester);

    expect(find.text('Por pagar'), findsNothing);
  });
}

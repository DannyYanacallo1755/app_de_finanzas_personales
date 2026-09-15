import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/use_cases/expected_expense_service.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/features/recurring/views/recurring_expenses_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import '../../../fakes/in_memory_repositories.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  testWidgets('creates a recurring expense from the form', (tester) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final budgets = InMemoryBudgetRepository();
    final expenses = InMemoryExpenseRepository();
    final recurring = InMemoryRecurringExpenseRepository();
    final app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(budgets: budgets, expenses: expenses),
      expected:
          ExpectedExpenseService(recurring: recurring, expenses: expenses),
    );
    addTearDown(app.dispose);

    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<RecurringExpenseRepository>.value(value: recurring),
        ChangeNotifierProvider<AppProvider>.value(value: app),
      ],
      child: const MaterialApp(home: RecurringExpensesScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Gastos esperados'), findsOneWidget);
    expect(find.text('Sin gastos esperados'), findsOneWidget);

    await tester.tap(find.byKey(const Key('recurring-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('recurring-amount')), '500');
    await tester.enterText(
        find.byKey(const Key('recurring-description')), 'Arriendo');
    await tester.tap(find.byKey(const Key('recurring-save')));
    await tester.pumpAndSettle();

    expect(find.text('Arriendo'), findsOneWidget);
    expect(recurring.items.values.single.amount, 500);
    expect(recurring.items.values.single.onDate, isNull);
    expect(find.textContaining('Cada mes'), findsOneWidget);
  });

  testWidgets('creates a one-time expected expense with today by default',
      (tester) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final budgets = InMemoryBudgetRepository();
    final expenses = InMemoryExpenseRepository();
    final recurring = InMemoryRecurringExpenseRepository();
    final app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(budgets: budgets, expenses: expenses),
      expected:
          ExpectedExpenseService(recurring: recurring, expenses: expenses),
    );
    addTearDown(app.dispose);

    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<RecurringExpenseRepository>.value(value: recurring),
        ChangeNotifierProvider<AppProvider>.value(value: app),
      ],
      child: const MaterialApp(home: RecurringExpensesScreen()),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('recurring-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('recurring-amount')), '120');
    await tester.enterText(
        find.byKey(const Key('recurring-description')), 'Dentista');
    await tester.tap(find.byKey(const Key('repeat-once')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('expected-date')), findsOneWidget);
    await tester.tap(find.byKey(const Key('recurring-save')));
    await tester.pumpAndSettle();

    final saved = recurring.items.values.single;
    final now = DateTime.now();
    expect(saved.onDate, isNotNull);
    expect(saved.onDate!.day, now.day);
    expect(saved.dayOfMonth, now.day);
    expect(find.textContaining('Solo el'), findsOneWidget);
  });
}

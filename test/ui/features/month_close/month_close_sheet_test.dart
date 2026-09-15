import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/features/month_close/views/month_close_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import '../../../fakes/in_memory_repositories.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  testWidgets('shows the leftover and carries it when closing',
      (tester) async {
    final budgets = InMemoryBudgetRepository();
    final expenses = InMemoryExpenseRepository();
    DateTime clock() => DateTime(2026, 9, 2);
    final app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(
          budgets: budgets, expenses: expenses, clock: clock),
      clock: clock,
    );
    addTearDown(app.dispose);
    budgets.budgets['2026-08'] =
        MonthlyBudget(monthKey: '2026-08', income: 1000, totalBudget: 800);
    await expenses.add(Expense(
      id: '',
      amount: 550,
      categoryId: 'food',
      description: 'Súper',
      date: DateTime(2026, 8, 10),
    ));

    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<BudgetRepository>.value(value: budgets),
        Provider<ExpenseRepository>.value(value: expenses),
        Provider<RecurringExpenseRepository>.value(
            value: InMemoryRecurringExpenseRepository()),
        ChangeNotifierProvider<AppProvider>.value(value: app),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => MonthCloseSheet.show(context, '2026-08'),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(find.text('Te sobraron'), findsOneWidget);
    expect(find.text(r'$450.00'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Usar la misma configuración'),
      200,
      scrollable: find.byType(Scrollable).last,
    );

    await tester.tap(find.byKey(const Key('month-close-confirm')));
    await tester.pumpAndSettle();

    expect(find.text('Te sobraron'), findsNothing);
    expect(budgets.budgets['2026-08']!.closed, isTrue);
    expect(budgets.budgets['2026-09']!.carryOver, 450);
    expect(budgets.budgets['2026-09']!.income, 1000);
  });
}

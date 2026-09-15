import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/ui/features/comparison/views/month_comparison_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import '../../../fakes/in_memory_repositories.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  testWidgets('shows monthly figures and category changes', (tester) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final budgets = InMemoryBudgetRepository();
    final expenses = InMemoryExpenseRepository();
    budgets.budgets['2026-08'] =
        MonthlyBudget(monthKey: '2026-08', income: 1000, totalBudget: 0);
    budgets.budgets['2026-09'] =
        MonthlyBudget(monthKey: '2026-09', income: 1000, totalBudget: 0);
    await expenses.add(Expense(
        id: '',
        amount: 300,
        categoryId: 'food',
        description: '',
        date: DateTime(2026, 8, 5)));
    await expenses.add(Expense(
        id: '',
        amount: 450,
        categoryId: 'food',
        description: '',
        date: DateTime(2026, 9, 5)));

    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<BudgetRepository>.value(value: budgets),
        Provider<ExpenseRepository>.value(value: expenses),
      ],
      child: const MaterialApp(
          home: MonthComparisonScreen(untilMonthKey: '2026-09')),
    ));
    await tester.pumpAndSettle();

    expect(find.text('agosto 2026'), findsOneWidget);
    expect(find.text('septiembre 2026'), findsOneWidget);
    expect(find.text('Promedio gastado'), findsOneWidget);
    expect(find.text(r'$375.00'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('+50%'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('+50%'), findsOneWidget);
  });
}

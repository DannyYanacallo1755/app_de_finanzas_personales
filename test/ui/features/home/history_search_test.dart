import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/monthly_budget.dart';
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

  testWidgets('history search and filters narrow the list', (tester) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final budgets = InMemoryBudgetRepository();
    final expenses = InMemoryExpenseRepository();
    budgets.budgets[MonthKey.of(now)] = MonthlyBudget(
        monthKey: MonthKey.of(now), income: 1000, totalBudget: 0);
    await expenses.add(Expense(
      id: '',
      amount: 3.5,
      categoryId: 'food',
      description: 'Café',
      date: DateTime(now.year, now.month, 1, 9),
    ));
    await expenses.add(Expense(
      id: '',
      amount: 40,
      categoryId: 'transport',
      description: 'Gasolina',
      date: DateTime(now.year, now.month, 1, 18),
    ));
    final app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(budgets: budgets, expenses: expenses),
    );
    addTearDown(app.dispose);
    await app.init();

    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<BudgetRepository>.value(value: budgets),
        Provider<ExpenseRepository>.value(value: expenses),
        ChangeNotifierProvider<AppProvider>.value(value: app),
      ],
      child: const MaterialApp(home: HomeScreen()),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'cafe');
    await tester.pumpAndSettle();
    expect(find.text('Café'), findsOneWidget);
    expect(find.text('Gasolina'), findsNothing);
    expect(find.textContaining('1 de 2 gastos'), findsOneWidget);

    await tester.tap(find.byKey(const Key('history-filters')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transporte'));
    await tester.tap(find.byKey(const Key('filters-apply')));
    await tester.pumpAndSettle();
    expect(find.text('Ningún gasto coincide'), findsOneWidget);

    await tester.tap(find.text('Limpiar filtros'));
    await tester.pumpAndSettle();
    expect(find.text('Café'), findsOneWidget);
    expect(find.text('Gasolina'), findsOneWidget);
  });
}

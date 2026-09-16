import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/features/expenses/views/add_expense_screen.dart';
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
  DateTime clock() => DateTime(2026, 9, 16, 10);
  const key = '2026-09';

  Future<AppProvider> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(
        budgets: budgets,
        expenses: expenses,
        clock: clock,
      ),
      clock: clock,
    );
    addTearDown(app.dispose);
    await app.init();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<BudgetRepository>.value(value: budgets),
          Provider<ExpenseRepository>.value(value: expenses),
          Provider<RecurringExpenseRepository>.value(
            value: InMemoryRecurringExpenseRepository(),
          ),
          ChangeNotifierProvider<AppProvider>.value(value: app),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return app;
  }

  Expense expense(
    String id,
    double amount,
    int day, {
    String description = '',
    PaymentMethod? method,
  }) => Expense(
    id: id,
    amount: amount,
    categoryId: 'food',
    description: description,
    date: DateTime(2026, 9, day, 13, 30),
    paymentMethod: method,
  );

  setUp(() async {
    budgets = InMemoryBudgetRepository();
    expenses = InMemoryExpenseRepository();
    budgets.budgets[key] = MonthlyBudget(
      monthKey: key,
      income: 1000,
      totalBudget: 0,
    );
    await expenses.add(expense('a', 12.5, 2, description: 'Almuerzo'));
    await expenses.add(
      expense('b', 40, 10, description: 'Súper', method: PaymentMethod.bank),
    );
    await expenses.add(expense('c', 7.5, 10));
    await expenses.add(
      Expense(
        id: 'd',
        amount: 60,
        categoryId: 'transport',
        description: 'Gasolina',
        date: DateTime(2026, 9, 5),
      ),
    );
  });

  testWidgets('tapping a category card opens its detail with the expenses', (
    tester,
  ) async {
    await pumpHome(tester);

    await tester.tap(find.byKey(const Key('category-card-food')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('category-detail')), findsOneWidget);
    expect(find.text('Comida'), findsWidgets);
    expect(find.text('3 gastos · septiembre 2026'), findsOneWidget);
    expect(find.text(r'$60.00'), findsOneWidget);
    expect(find.text('50% de lo gastado este mes'), findsOneWidget);
    expect(find.byKey(const Key('category-trace')), findsOneWidget);
    // Datos rápidos.
    expect(find.text('Mayor'), findsOneWidget);
    expect(find.text('Súper'), findsWidgets);
    expect(find.text('Promedio'), findsOneWidget);
    expect(find.text(r'$20.00'), findsOneWidget);
    // Un gasto sin descripción muestra el nombre de la categoría.
    expect(find.byKey(const Key('category-expense-c')), findsOneWidget);
    expect(find.text('13:30 · Banco'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('category-detail')),
        matching: find.text('Gasolina'),
      ),
      findsNothing,
    );
  });

  testWidgets('shows the category budget and how much is left', (tester) async {
    budgets.budgets[key] = MonthlyBudget(
      monthKey: key,
      income: 1000,
      totalBudget: 500,
      useCategoryBudgets: true,
      categoryBudgets: const {'food': 100, 'transport': 50},
    );
    await pumpHome(tester);

    await tester.tap(find.byKey(const Key('category-card-food')));
    await tester.pumpAndSettle();
    expect(find.text(r'Presupuesto $100.00'), findsOneWidget);
    expect(find.text(r'quedan $40.00'), findsOneWidget);

    // El gráfico de barras también abre el detalle; transporte está excedido.
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('category-card-transport')));
    await tester.pumpAndSettle();
    expect(find.text(r'excedido por $10.00'), findsOneWidget);
  });

  testWidgets('tapping an expense opens it for editing', (tester) async {
    await pumpHome(tester);
    await tester.tap(find.byKey(const Key('category-card-food')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('category-expense-b')));
    await tester.pumpAndSettle();

    expect(find.byType(AddExpenseScreen), findsOneWidget);
  });
}

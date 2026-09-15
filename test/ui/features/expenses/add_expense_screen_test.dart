import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/features/expenses/views/add_expense_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import '../../../fakes/in_memory_repositories.dart';

void main() {
  group('AddExpenseScreen.defaultDateFor', () {
    test('uses now when viewing the current month', () {
      final now = DateTime(2026, 9, 15, 18, 30);

      expect(AddExpenseScreen.defaultDateFor(DateTime(2026, 9), now), now);
    });

    test('uses the last day of a past month at noon', () {
      expect(
        AddExpenseScreen.defaultDateFor(
            DateTime(2026, 2), DateTime(2026, 9, 15)),
        DateTime(2026, 2, 28, 12),
      );
    });
  });

  testWidgets('saves the selected payment method', (tester) async {
    await initializeDateFormatting('es_ES');
    final budgets = InMemoryBudgetRepository();
    final expenses = InMemoryExpenseRepository();
    final app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(budgets: budgets, expenses: expenses),
    );
    addTearDown(app.dispose);

    await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const AddExpenseScreen())),
              child: const Text('nuevo'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('nuevo'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, '12.5');
    await tester.scrollUntilVisible(
      find.text('Banco'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Banco'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Añadir gasto'));
    await tester.pumpAndSettle();

    final saved = expenses.all.single;
    expect(saved.amount, 12.5);
    expect(saved.paymentMethod, PaymentMethod.bank);
  });

  testWidgets('shows an error and stays open when saving fails',
      (tester) async {
    await initializeDateFormatting('es_ES');
    final budgets = InMemoryBudgetRepository();
    final expenses = InMemoryExpenseRepository()
      ..failWritesWith = StateError('offline');
    final app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(budgets: budgets, expenses: expenses),
    );
    addTearDown(app.dispose);

    await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: const MaterialApp(home: AddExpenseScreen()),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, '12.5');
    await tester.tap(find.text('Añadir gasto'));
    await tester.pumpAndSettle();

    expect(find.text('No se pudo guardar. Inténtalo de nuevo.'), findsOneWidget);
    expect(find.byType(AddExpenseScreen), findsOneWidget);
    expect(expenses.all, isEmpty);
  });
}

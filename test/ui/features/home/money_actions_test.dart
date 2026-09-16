import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/payment_method.dart';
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
  late String key;

  DateTime clock() => DateTime(2026, 9, 16, 10);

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

  setUp(() {
    key = MonthKey.of(clock());
    budgets = InMemoryBudgetRepository();
    expenses = InMemoryExpenseRepository();
    budgets.budgets[key] = MonthlyBudget(
      monthKey: key,
      income: 400,
      incomeCash: 0,
      incomeBank: 400,
      splitIncome: true,
      totalBudget: 0,
    );
  });

  testWidgets('adds a fortnight income to the bank from home', (tester) async {
    final app = await pumpHome(tester);

    await tester.tap(find.byKey(const Key('hero-add-income')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('income-suggestion-Quincena')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('income-amount')), '200');
    // Banco viene seleccionado por defecto.
    await tester.tap(find.byKey(const Key('income-save')));
    await tester.pumpAndSettle();

    final income = app.additionalIncomes.single;
    expect(income.label, 'Quincena');
    expect(income.amount, 200);
    expect(income.method, PaymentMethod.bank);
    expect(income.date, clock());
    expect(app.balance, 600);
    expect(app.remainingByMethod(PaymentMethod.bank), 600);
    expect(find.byKey(const Key('income-save')), findsNothing);
  });

  testWidgets('income sheet validates and can be cancelled', (tester) async {
    final app = await pumpHome(tester);

    await tester.tap(find.byKey(const Key('hero-add-income')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('income-save')));
    await tester.pumpAndSettle();
    expect(find.text('Ponle un nombre'), findsOneWidget);
    expect(find.text('Introduce un importe válido'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(app.additionalIncomes, isEmpty);
    expect(find.byKey(const Key('income-save')), findsNothing);
  });

  testWidgets('a withdrawal moves money from bank to cash', (tester) async {
    final app = await pumpHome(tester);

    await tester.tap(find.byKey(const Key('hero-move-money')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('move-amount')), '20');
    await tester.pumpAndSettle();
    // Vista previa de cómo queda cada lado.
    expect(find.text(r'$380.00'), findsOneWidget);
    expect(find.text(r'$20.00'), findsOneWidget);
    await tester.tap(find.byKey(const Key('move-save')));
    await tester.pumpAndSettle();

    expect(app.transfers.single.isWithdrawal, isTrue);
    expect(app.transfers.single.amount, 20);
    expect(app.balance, 400);
    expect(app.remainingByMethod(PaymentMethod.bank), 380);
    expect(app.remainingByMethod(PaymentMethod.cash), 20);
  });

  testWidgets('a deposit moves money from cash to bank', (tester) async {
    budgets.budgets[key] = MonthlyBudget(
      monthKey: key,
      income: 400,
      incomeCash: 100,
      incomeBank: 300,
      splitIncome: true,
      totalBudget: 0,
    );
    final app = await pumpHome(tester);

    await tester.tap(find.byKey(const Key('hero-move-money')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('move-deposit')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('move-amount')), '50');
    await tester.tap(find.byKey(const Key('move-save')));
    await tester.pumpAndSettle();

    expect(app.transfers.single.isWithdrawal, isFalse);
    expect(app.remainingByMethod(PaymentMethod.cash), 50);
    expect(app.remainingByMethod(PaymentMethod.bank), 350);
  });

  testWidgets('the wallet sheet lists and removes incomes and transfers', (
    tester,
  ) async {
    final app = await pumpHome(tester);
    await tester.tap(find.byKey(const Key('hero-add-income')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('income-label')), 'Bono');
    await tester.enterText(find.byKey(const Key('income-amount')), '100');
    await tester.tap(find.byKey(const Key('income-method-cash')));
    await tester.tap(find.byKey(const Key('income-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hero-move-money')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('move-amount')), '20');
    await tester.tap(find.byKey(const Key('move-save')));
    await tester.pumpAndSettle();
    expect(app.remainingByMethod(PaymentMethod.cash), 120);

    await tester.tap(find.byKey(const Key('hero-wallet')));
    await tester.pumpAndSettle();
    expect(find.text('Efectivo y banco'), findsOneWidget);
    expect(find.text('Bono'), findsOneWidget);
    expect(find.text('Retiro'), findsOneWidget);

    final incomeId = app.additionalIncomes.single.id;
    await tester.tap(
      find.descendant(
        of: find.byKey(Key('wallet-income-$incomeId')),
        matching: find.byIcon(Icons.close_rounded),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('¿Quitar Bono?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('wallet-delete-confirm')));
    await tester.pumpAndSettle();

    expect(app.additionalIncomes, isEmpty);
    expect(app.remainingByMethod(PaymentMethod.cash), 20);
    expect(find.text('Ninguno este mes.'), findsOneWidget);

    final transferId = app.transfers.single.id;
    await tester.tap(
      find.descendant(
        of: find.byKey(Key('wallet-transfer-$transferId')),
        matching: find.byIcon(Icons.close_rounded),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('wallet-delete-confirm')));
    await tester.pumpAndSettle();

    expect(app.transfers, isEmpty);
    expect(app.remainingByMethod(PaymentMethod.cash), 0);
  });

  testWidgets('cash and bank pills appear once a transfer exists even '
      'without split income', (tester) async {
    budgets.budgets[key] = MonthlyBudget(
      monthKey: key,
      income: 400,
      totalBudget: 0,
    );
    await pumpHome(tester);
    expect(find.byKey(const Key('hero-wallet')), findsNothing);

    await tester.tap(find.byKey(const Key('hero-move-money')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('move-amount')), '20');
    await tester.tap(find.byKey(const Key('move-save')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hero-wallet')), findsOneWidget);
  });
}

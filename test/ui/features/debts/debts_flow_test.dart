import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/contact_repository.dart';
import 'package:contador/data/repositories/debt_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/debt.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/features/home/views/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import '../../../fakes/in_memory_repositories.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  late InMemoryBudgetRepository budgets;
  late InMemoryExpenseRepository expenses;
  late InMemoryDebtRepository debts;
  late InMemoryContactRepository contacts;

  DateTime clock() => DateTime(2026, 11, 26, 10);

  Future<AppProvider> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // Se crean dentro del test para que sus streams usen el reloj del test.
    budgets = InMemoryBudgetRepository();
    expenses = InMemoryExpenseRepository();
    debts = InMemoryDebtRepository();
    contacts = InMemoryContactRepository();
    budgets.budgets['2026-11'] = MonthlyBudget(
      monthKey: '2026-11',
      income: 1000,
      incomeCash: 200,
      incomeBank: 800,
      splitIncome: true,
      totalBudget: 600,
    );
    final app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(
        budgets: budgets,
        expenses: expenses,
        clock: clock,
      ),
      debts: debts,
      contacts: contacts,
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
          Provider<DebtRepository>.value(value: debts),
          Provider<ContactRepository>.value(value: contacts),
          ChangeNotifierProvider<AppProvider>.value(value: app),
        ],
        child: const MaterialApp(
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: [Locale('es', 'ES')],
          home: HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return app;
  }

  /// Algunos streams cancelados terminan en la zona real: se deja correr.
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  testWidgets('register a loan with a new contact from the Deber button', (
    tester,
  ) async {
    final app = await pumpHome(tester);

    await tester.tap(find.byKey(const Key('hero-debt')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('new-debt-loan')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Adelanto del banco'));
    await tester.enterText(find.byKey(const Key('loan-amount')), '300');
    await tester.tap(find.byKey(const Key('debt-contact')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contact-picker-new')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('contact-name')), 'Banco X');
    await tester.tap(find.byKey(const Key('contact-add-account')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Banco'),
      'Pichincha',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Número de cuenta'),
      '2201234567',
    );
    await tester.tap(find.byKey(const Key('contact-save')));
    await settle(tester);

    expect(find.text('Banco X'), findsWidgets);
    await tester.ensureVisible(find.byKey(const Key('loan-save')));
    await tester.tap(find.byKey(const Key('loan-save')));
    await settle(tester);

    final debt = app.openDebts.single;
    expect(debt.title, 'Adelanto del banco');
    expect(debt.contactName, 'Banco X');
    expect(debt.amount, 300);
    expect(app.contacts.single.accounts.single.number, '2201234567');
    expect(app.balance, 1300);
    expect(find.byKey(const Key('hero-owed')), findsOneWidget);
  });

  testWidgets('an expense marked "Lo debo" becomes a debt', (tester) async {
    final app = await pumpHome(tester);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '25');
    await tester.ensureVisible(find.byKey(const Key('expense-method-credit')));
    await tester.tap(find.byKey(const Key('expense-method-credit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('debt-contact')), findsOneWidget);

    await tester.tap(find.text('Añadir gasto').last);
    await settle(tester);

    expect(app.totalSpent, 25);
    expect(app.balance, 1000);
    final debt = app.openDebts.single;
    expect(debt.kind, DebtKind.owed);
    expect(debt.amount, 25);
  });

  testWidgets('pay a debt from its detail and see the movement', (
    tester,
  ) async {
    final app = await pumpHome(tester);
    await app.createLoan(
      title: 'Préstamo',
      amount: 100,
      date: DateTime(2026, 11, 10),
      method: PaymentMethod.bank,
    );
    await settle(tester);

    await tester.tap(find.byKey(const Key('hero-owed')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('debt-tile-${app.openDebts.single.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('debt-pay')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('pay-amount')), '40');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('pay-save')));
    await tester.tap(find.byKey(const Key('pay-save')));
    await settle(tester);

    final debt = app.debts.single;
    expect(debt.remaining, 60);
    expect(app.balance, 1060);
    expect(app.debtMovements.map((m) => m.amount), [100, -40]);
  });
}

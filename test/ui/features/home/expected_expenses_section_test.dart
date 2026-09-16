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

  Future<AppProvider> pumpHome(
    WidgetTester tester, {
    DateTime Function()? clock,
  }) async {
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
      expected: ExpectedExpenseService(
        recurring: recurring,
        expenses: expenses,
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
          Provider<RecurringExpenseRepository>.value(value: recurring),
          ChangeNotifierProvider<AppProvider>.value(value: app),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return app;
  }

  late String key;

  setUp(() {
    key = MonthKey.of(DateTime.now());
    budgets = InMemoryBudgetRepository();
    expenses = InMemoryExpenseRepository();
    recurring = InMemoryRecurringExpenseRepository();
    budgets.budgets[key] = MonthlyBudget(
      monthKey: key,
      income: 1000,
      totalBudget: 0,
    );
    recurring.items['luz'] = RecurringExpense(
      id: 'luz',
      amount: 25,
      categoryId: 'services',
      description: 'Luz',
      dayOfMonth: 1,
      startMonth: key,
    );
  });

  testWidgets('registers a due expected expense with the confirmed amount', (
    tester,
  ) async {
    await pumpHome(tester);

    expect(find.text('Por pagar'), findsOneWidget);
    await tester.tap(find.byKey(Key('expected-register-luz-$key')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('expected-amount')), '31.40');
    await tester.tap(find.byKey(const Key('expected-confirm')));
    await tester.pumpAndSettle();

    expect(expenses.all.single.amount, 31.4);
    expect(find.text('Por pagar'), findsNothing);
  });

  testWidgets('skipping removes the item without registering', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.byKey(Key('expected-register-luz-$key')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Omitir este mes'));
    await tester.pumpAndSettle();

    expect(expenses.all, isEmpty);
    expect(find.text('Por pagar'), findsNothing);
  });

  testWidgets('rejects a zero amount', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.byKey(Key('expected-register-luz-$key')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('expected-amount')), '0');
    await tester.tap(find.byKey(const Key('expected-confirm')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('expected-amount')), findsOneWidget);
    expect(expenses.all, isEmpty);
  });

  testWidgets('pays part now and the rest later', (tester) async {
    recurring.items['luz'] = RecurringExpense(
      id: 'luz',
      amount: 150,
      categoryId: 'services',
      description: 'Luz',
      dayOfMonth: 1,
      startMonth: key,
    );
    await pumpHome(tester);

    await tester.tap(find.byKey(Key('expected-register-luz-$key')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('expected-amount')), '69');
    await tester.pumpAndSettle();
    // Un monto menor a lo que falta deja el esperado abierto.
    expect(
      tester
          .widget<SwitchListTile>(find.byKey(const Key('expected-close')))
          .value,
      isFalse,
    );
    await tester.tap(find.byKey(const Key('expected-confirm')));
    await tester.pumpAndSettle();

    expect(expenses.all.single.amount, 69);
    expect(find.text('Por pagar'), findsOneWidget);
    expect(find.textContaining('Pagado \$69.00 de \$150.00'), findsOneWidget);

    await tester.tap(find.byKey(Key('expected-register-luz-$key')));
    await tester.pumpAndSettle();
    // Se precarga lo que falta y se da por pagado.
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('expected-amount')))
          .controller!
          .text,
      '81.00',
    );
    expect(
      tester
          .widget<SwitchListTile>(find.byKey(const Key('expected-close')))
          .value,
      isTrue,
    );
    await tester.tap(find.byKey(const Key('expected-confirm')));
    await tester.pumpAndSettle();

    expect(expenses.all.map((e) => e.amount).toSet(), {69, 81});
    expect(find.text('Por pagar'), findsNothing);
  });

  testWidgets('can close with a partial amount by keeping the switch on', (
    tester,
  ) async {
    await pumpHome(tester);

    await tester.tap(find.byKey(Key('expected-register-luz-$key')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('expected-amount')), '23');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expected-close')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expected-confirm')));
    await tester.pumpAndSettle();

    expect(expenses.all.single.amount, 23);
    expect(find.text('Por pagar'), findsNothing);
  });

  testWidgets('closes an entry with partial payments without paying more', (
    tester,
  ) async {
    await pumpHome(tester);
    await tester.tap(find.byKey(Key('expected-register-luz-$key')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('expected-amount')), '10');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expected-confirm')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(Key('expected-register-luz-$key')));
    await tester.pumpAndSettle();
    expect(find.text('Omitir este mes'), findsNothing);
    await tester.tap(find.text('Cerrar sin más pagos'));
    await tester.pumpAndSettle();

    expect(expenses.all.single.amount, 10);
    expect(find.text('Por pagar'), findsNothing);
  });

  testWidgets('shows nothing without expected items', (tester) async {
    recurring.items.clear();
    await pumpHome(tester);

    expect(find.text('Por pagar'), findsNothing);
  });

  group('with a fixed clock', () {
    DateTime clock() => DateTime(2026, 9, 10, 12);

    setUp(() {
      budgets.budgets['2026-09'] = MonthlyBudget(
        monthKey: '2026-09',
        income: 1000,
        totalBudget: 0,
      );
    });

    testWidgets('lists last month unpaid as overdue and registers it there', (
      tester,
    ) async {
      recurring.items['luz'] = const RecurringExpense(
        id: 'luz',
        amount: 25,
        categoryId: 'services',
        description: 'Luz',
        dayOfMonth: 1,
        startMonth: '2026-08',
      );
      await pumpHome(tester, clock: clock);

      expect(find.textContaining('Vencido'), findsNWidgets(2));
      await tester.tap(find.byKey(const Key('expected-register-luz-2026-08')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('expected-amount')), '27');
      await tester.tap(find.byKey(const Key('expected-confirm')));
      await tester.pumpAndSettle();

      expect(expenses.all.single.id, 'rec_luz_2026-08');
      expect(expenses.all.single.date.month, 8);
      expect(
        find.byKey(const Key('expected-register-luz-2026-08')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('expected-register-luz-2026-09')),
        findsOneWidget,
      );
    });

    testWidgets('an upcoming item can be paid ahead', (tester) async {
      recurring.items['luz'] = const RecurringExpense(
        id: 'luz',
        amount: 25,
        categoryId: 'services',
        description: 'Luz',
        dayOfMonth: 17,
        startMonth: '2026-09',
      );
      await pumpHome(tester, clock: clock);

      expect(find.textContaining('Próximo'), findsOneWidget);
      await tester.tap(find.byKey(const Key('expected-register-luz-2026-09')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('expected-confirm')));
      await tester.pumpAndSettle();

      expect(expenses.all.single.amount, 25);
      expect(expenses.all.single.date, DateTime(2026, 9, 10, 12));
      expect(find.text('Por pagar'), findsNothing);
    });

    testWidgets('says "Vence hoy" using the provider clock', (tester) async {
      recurring.items['luz'] = const RecurringExpense(
        id: 'luz',
        amount: 25,
        categoryId: 'services',
        description: 'Luz',
        dayOfMonth: 10,
        startMonth: '2026-09',
      );
      await pumpHome(tester, clock: clock);

      expect(find.textContaining('Vence hoy'), findsOneWidget);
      expect(find.textContaining('Vencido'), findsNothing);
    });
  });

  testWidgets('reloads expected expenses when the app resumes', (tester) async {
    await pumpHome(tester);
    recurring.items['agua'] = RecurringExpense(
      id: 'agua',
      amount: 18,
      categoryId: 'services',
      description: 'Agua',
      dayOfMonth: 1,
      startMonth: key,
    );
    expect(find.text('Agua'), findsNothing);

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();

    expect(find.text('Agua'), findsOneWidget);
  });
}

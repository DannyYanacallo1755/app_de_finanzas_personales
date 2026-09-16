import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/domain/use_cases/expected_expense_service.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/features/recurring/views/recurring_expenses_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import '../../../fakes/in_memory_repositories.dart';

class _FailingSaveRepository extends InMemoryRecurringExpenseRepository {
  @override
  Future<void> save(RecurringExpense item) async => throw StateError('offline');
}

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  Future<void> pumpScreen(
    WidgetTester tester,
    InMemoryRecurringExpenseRepository recurring,
  ) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final budgets = InMemoryBudgetRepository();
    final expenses = InMemoryExpenseRepository();
    final app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(budgets: budgets, expenses: expenses),
      expected: ExpectedExpenseService(
        recurring: recurring,
        expenses: expenses,
      ),
    );
    addTearDown(app.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<RecurringExpenseRepository>.value(value: recurring),
          ChangeNotifierProvider<AppProvider>.value(value: app),
        ],
        child: const MaterialApp(home: RecurringExpensesScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('date picker range', () {
    test('goes from the first day of last month to two years ahead', () {
      final range = RecurringExpensesScreen.datePickerRange(
        DateTime(2026, 1, 15, 18),
      );

      expect(range.first, DateTime(2025, 12, 1));
      expect(range.last, DateTime(2028, 1, 15));
    });

    test('clampDate keeps dates inside the range', () {
      final first = DateTime(2026, 8, 1);
      final last = DateTime(2028, 9, 15);

      expect(
        RecurringExpensesScreen.clampDate(DateTime(2025, 3, 2), first, last),
        first,
      );
      expect(
        RecurringExpensesScreen.clampDate(DateTime(2030, 1, 1), first, last),
        last,
      );
      expect(
        RecurringExpensesScreen.clampDate(DateTime(2026, 9, 20), first, last),
        DateTime(2026, 9, 20),
      );
    });
  });

  testWidgets('editing an old one-time item opens the date picker', (
    tester,
  ) async {
    final recurring = InMemoryRecurringExpenseRepository();
    final old = DateTime(DateTime.now().year - 1, 1, 10);
    recurring.items['r1'] = RecurringExpense(
      id: 'r1',
      amount: 80,
      categoryId: 'health',
      description: 'Viejo',
      dayOfMonth: 10,
      startMonth: MonthKey.of(old),
      onDate: old,
    );
    await pumpScreen(tester, recurring);

    await tester.tap(find.text('Viejo'));
    await tester.pumpAndSettle();
    // El campo sigue mostrando la fecha guardada aunque quede fuera del rango.
    expect(
      find.descendant(
        of: find.byKey(const Key('expected-date')),
        matching: find.text(AppTheme.formatDate(old)),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('expected-date')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(DatePickerDialog), findsOneWidget);
  });

  testWidgets('a failed toggle says it could not save', (tester) async {
    final recurring = _FailingSaveRepository();
    recurring.items['r1'] = RecurringExpense(
      id: 'r1',
      amount: 30,
      categoryId: 'services',
      description: 'Internet',
      dayOfMonth: 20,
      startMonth: MonthKey.of(DateTime.now()),
    );
    await pumpScreen(tester, recurring);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(
      find.text('No se pudo guardar. Inténtalo de nuevo.'),
      findsOneWidget,
    );
  });

  testWidgets('an item paid this month can be reopened', (tester) async {
    final recurring = InMemoryRecurringExpenseRepository();
    final month = MonthKey.of(DateTime.now());
    recurring.items['r1'] = RecurringExpense(
      id: 'r1',
      amount: 30,
      categoryId: 'services',
      description: 'Internet',
      dayOfMonth: 20,
      startMonth: month,
      lastGeneratedMonth: month,
    );
    await pumpScreen(tester, recurring);
    expect(find.textContaining('Pagado este mes'), findsOneWidget);

    await tester.tap(find.byKey(const Key('recurring-reopen-r1')));
    await tester.pumpAndSettle();

    expect(recurring.items['r1']!.lastGeneratedMonth, MonthKey.previous(month));
    expect(find.textContaining('Pagado este mes'), findsNothing);
    expect(find.byKey(const Key('recurring-reopen-r1')), findsNothing);
  });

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
      expected: ExpectedExpenseService(
        recurring: recurring,
        expenses: expenses,
      ),
    );
    addTearDown(app.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<RecurringExpenseRepository>.value(value: recurring),
          ChangeNotifierProvider<AppProvider>.value(value: app),
        ],
        child: const MaterialApp(home: RecurringExpensesScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Gastos esperados'), findsOneWidget);
    expect(find.text('Sin gastos esperados'), findsOneWidget);

    await tester.tap(find.byKey(const Key('recurring-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('recurring-amount')), '500');
    await tester.enterText(
      find.byKey(const Key('recurring-description')),
      'Arriendo',
    );
    await tester.tap(find.byKey(const Key('recurring-save')));
    await tester.pumpAndSettle();

    expect(find.text('Arriendo'), findsOneWidget);
    expect(recurring.items.values.single.amount, 500);
    expect(recurring.items.values.single.onDate, isNull);
    expect(find.textContaining('Cada mes'), findsOneWidget);
  });

  testWidgets('creates a one-time expected expense with today by default', (
    tester,
  ) async {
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
      expected: ExpectedExpenseService(
        recurring: recurring,
        expenses: expenses,
      ),
    );
    addTearDown(app.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<RecurringExpenseRepository>.value(value: recurring),
          ChangeNotifierProvider<AppProvider>.value(value: app),
        ],
        child: const MaterialApp(home: RecurringExpensesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('recurring-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('recurring-amount')), '120');
    await tester.enterText(
      find.byKey(const Key('recurring-description')),
      'Dentista',
    );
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

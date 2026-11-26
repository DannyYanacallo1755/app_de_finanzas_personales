import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/core/widgets/expense_tile.dart';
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

  Future<AppProvider> pumpHome(
    WidgetTester tester, {
    List<Expense> seed = const [],
  }) async {
    // Se crea dentro del test para que su stream use el reloj falso del test.
    expenses = InMemoryExpenseRepository();
    for (final e in seed) {
      await expenses.add(e);
    }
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
    budgets = InMemoryBudgetRepository();
    budgets.budgets['2026-07'] = MonthlyBudget(
      monthKey: '2026-07',
      income: 1000,
      totalBudget: 0,
      closed: true,
      closingBalance: 120,
    );
    budgets.budgets['2026-08'] = MonthlyBudget(
      monthKey: '2026-08',
      income: 1000,
      totalBudget: 0,
      closeDismissed: true,
    );
    budgets.budgets['2026-09'] = MonthlyBudget(
      monthKey: '2026-09',
      income: 1000,
      totalBudget: 0,
    );
  });

  /// Cambiar de mes cancela un stream cuyo `cancel()` termina en la zona
  /// real; se deja correr el bucle real un instante y luego se asienta.
  Future<void> settleMonthChange(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  Future<void> openCalendar(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('month-picker-open-calendar')));
    await tester.pumpAndSettle();
  }

  testWidgets('tapping the month opens the calendar with each status', (
    tester,
  ) async {
    await pumpHome(tester);
    await openCalendar(tester);

    expect(find.text('2026'), findsOneWidget);
    final july = find.byKey(const Key('calendar-month-2026-07'));
    expect(
      find.descendant(of: july, matching: find.text('+\$120')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('calendar-month-2026-08')),
        matching: find.text('Sin cerrar'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('calendar-month-2026-09')),
        matching: find.text('Este mes'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a future month cannot be opened', (tester) async {
    final app = await pumpHome(tester);
    await openCalendar(tester);

    await tester.tap(find.byKey(const Key('calendar-month-2026-12')));
    await tester.pumpAndSettle();

    expect(app.monthKey, '2026-09');
    expect(find.byKey(const Key('calendar-month-2026-12')), findsOneWidget);
  });

  testWidgets('picking a closed month shows it read-only', (tester) async {
    final app = await pumpHome(
      tester,
      seed: [
        Expense(
          id: '',
          amount: 30,
          categoryId: 'food',
          description: 'Pan',
          date: DateTime(2026, 7, 4),
        ),
      ],
    );
    expect(find.byType(FloatingActionButton), findsOneWidget);

    await openCalendar(tester);
    await tester.tap(find.byKey(const Key('calendar-month-2026-07')));
    await settleMonthChange(tester);

    expect(app.monthKey, '2026-07');
    expect(app.isReadOnly, isTrue);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byKey(const Key('hero-add-income')), findsNothing);
    // El gasto se ve, pero no se puede abrir para editarlo.
    expect(app.expenses, hasLength(1));
    await tester.scrollUntilVisible(
      find.byType(ExpenseTile),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byType(ExpenseTile).first);
    await tester.pumpAndSettle();
    expect(find.text('Editar gasto'), findsNothing);
    expect(find.byType(ExpenseTile), findsWidgets);
  });

  testWidgets('picking an open past month keeps it editable', (tester) async {
    final app = await pumpHome(tester);
    await openCalendar(tester);
    await tester.tap(find.byKey(const Key('calendar-month-2026-08')));
    await settleMonthChange(tester);

    expect(app.monthKey, '2026-08');
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('the year can go back to years with data but not forward', (
    tester,
  ) async {
    budgets.budgets['2025-12'] = MonthlyBudget(
      monthKey: '2025-12',
      totalBudget: 0,
      closed: true,
      closingBalance: -40,
    );
    await pumpHome(tester);
    await openCalendar(tester);

    await tester.tap(find.byIcon(Icons.chevron_right_rounded).last);
    await tester.pumpAndSettle();
    expect(find.text('2026'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.chevron_left_rounded).last);
    await tester.pumpAndSettle();
    expect(find.text('2025'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('calendar-month-2025-12')),
        matching: find.text('−\$40'),
      ),
      findsOneWidget,
    );
  });
}

import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:contador/domain/use_cases/recurring_expense_generator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/in_memory_repositories.dart';

RecurringExpense _item({
  String id = 'r1',
  int day = 5,
  bool active = true,
  String? startMonth = '2026-09',
}) =>
    RecurringExpense(
      id: id,
      amount: 500,
      categoryId: 'home',
      description: 'Arriendo',
      dayOfMonth: day,
      paymentMethod: PaymentMethod.bank,
      active: active,
      startMonth: startMonth,
    );

void main() {
  late InMemoryRecurringExpenseRepository recurring;
  late InMemoryExpenseRepository expenses;
  late RecurringExpenseGenerator generator;

  setUp(() {
    recurring = InMemoryRecurringExpenseRepository();
    expenses = InMemoryExpenseRepository();
    generator =
        RecurringExpenseGenerator(recurring: recurring, expenses: expenses);
  });

  test('registers a due recurring expense once per month', () async {
    recurring.items['r1'] = _item();

    final first = await generator.generateDue('2026-09', DateTime(2026, 9, 10));
    final second =
        await generator.generateDue('2026-09', DateTime(2026, 9, 11));

    expect(first, hasLength(1));
    expect(second, isEmpty);
    final saved = expenses.all.single;
    expect(saved.date, DateTime(2026, 9, 5, 9));
    expect(saved.recurringId, 'r1');
    expect(saved.paymentMethod, PaymentMethod.bank);
    expect(recurring.items['r1']!.lastGeneratedMonth, '2026-09');
  });

  test('waits until the day arrives and reports it as pending', () async {
    recurring.items['r1'] = _item(day: 20);

    expect(await generator.generateDue('2026-09', DateTime(2026, 9, 10, 23)),
        isEmpty);
    expect((await generator.pending('2026-09')).single.id, 'r1');
  });

  test('registers on its day at any hour', () async {
    recurring.items['r1'] = _item(day: 10);

    expect(await generator.generateDue('2026-09', DateTime(2026, 9, 10, 0, 5)),
        hasLength(1));
    expect(await generator.pending('2026-09'), isEmpty);
  });

  test('skips paused items and months before the start', () async {
    recurring.items['r1'] = _item(id: 'r1', active: false);
    recurring.items['r2'] = _item(id: 'r2', startMonth: '2026-10');

    expect(await generator.generateDue('2026-09', DateTime(2026, 9, 30)),
        isEmpty);
    expect(await generator.pending('2026-09'), isEmpty);
  });

  test('uses the last day in shorter months', () async {
    recurring.items['r1'] = _item(day: 31, startMonth: null);

    final created =
        await generator.generateDue('2027-02', DateTime(2027, 2, 28));

    expect(created.single.date, DateTime(2027, 2, 28, 9));
  });

  test('regenerating after a lost lastGeneratedMonth save does not duplicate',
      () async {
    recurring.items['r1'] = _item();

    await generator.generateDue('2026-09', DateTime(2026, 9, 10));
    // Simula que se perdió el guardado de lastGeneratedMonth.
    expect(recurring.items['r1']!.lastGeneratedMonth, '2026-09');
    recurring.items['r1'] = _item();
    await generator.generateDue('2026-09', DateTime(2026, 9, 10));

    expect(expenses.all, hasLength(1));
    expect(expenses.all.single.id, 'rec_r1_2026-09');
  });
}

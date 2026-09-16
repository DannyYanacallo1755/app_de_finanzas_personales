import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:contador/domain/use_cases/expected_expense_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/in_memory_repositories.dart';

RecurringExpense _item({
  String id = 'r1',
  int day = 5,
  bool active = true,
  String? startMonth = '2026-09',
  DateTime? onDate,
  String? lastGeneratedMonth,
}) => RecurringExpense(
  id: id,
  amount: 500,
  categoryId: 'home',
  description: 'Arriendo',
  dayOfMonth: day,
  paymentMethod: PaymentMethod.bank,
  active: active,
  startMonth: startMonth,
  onDate: onDate,
  lastGeneratedMonth: lastGeneratedMonth,
);

void main() {
  late InMemoryRecurringExpenseRepository recurring;
  late InMemoryExpenseRepository expenses;
  late ExpectedExpenseService service;

  setUp(() {
    recurring = InMemoryRecurringExpenseRepository();
    expenses = InMemoryExpenseRepository();
    service = ExpectedExpenseService(recurring: recurring, expenses: expenses);
  });

  group('pendingFor', () {
    test('marks due items up to today and sorts by date', () async {
      recurring.items['r1'] = _item(id: 'r1', day: 20);
      recurring.items['r2'] = _item(id: 'r2', day: 10);
      recurring.items['r3'] = _item(
        id: 'r3',
        startMonth: null,
        onDate: DateTime(2026, 9, 3),
      );

      final pending = await service.pendingFor(
        '2026-09',
        DateTime(2026, 9, 10, 0, 5),
      );

      expect(pending.map((e) => e.item.id), ['r3', 'r2', 'r1']);
      expect(pending.map((e) => e.isDue), [true, true, false]);
      expect(pending.first.date, DateTime(2026, 9, 3, 9));
    });

    test(
      'excludes paused, already registered and one-time of other months',
      () async {
        recurring.items['r1'] = _item(id: 'r1', active: false);
        recurring.items['r2'] = _item(id: 'r2', lastGeneratedMonth: '2026-09');
        recurring.items['r3'] = _item(
          id: 'r3',
          startMonth: null,
          onDate: DateTime(2026, 10, 3),
        );
        recurring.items['r4'] = _item(id: 'r4', startMonth: '2026-10');

        expect(
          await service.pendingFor('2026-09', DateTime(2026, 9, 30)),
          isEmpty,
        );
      },
    );

    test('lists an unpaid monthly item of the previous month as due', () async {
      recurring.items['r1'] = _item(id: 'r1', day: 20, startMonth: '2026-06');

      final pending = await service.pendingFor(
        '2026-09',
        DateTime(2026, 9, 10),
      );

      expect(pending.map((e) => e.monthKey), ['2026-08', '2026-09']);
      expect(pending.map((e) => e.isDue), [true, false]);
      expect(pending.first.date, DateTime(2026, 8, 20, 9));
      expect(pending.last.date, DateTime(2026, 9, 20, 9));
    });

    test('lists an unpaid one-time item dated last month', () async {
      recurring.items['r1'] = _item(
        id: 'r1',
        startMonth: null,
        onDate: DateTime(2026, 8, 25),
      );

      final pending = await service.pendingFor('2026-09', DateTime(2026, 9, 1));

      expect(pending.single.monthKey, '2026-08');
      expect(pending.single.isDue, isTrue);
      expect(pending.single.date, DateTime(2026, 8, 25, 9));
    });

    test(
      'hides the previous month once it was registered or skipped',
      () async {
        recurring.items['r1'] = _item(
          id: 'r1',
          startMonth: '2026-08',
          lastGeneratedMonth: '2026-08',
        );
        recurring.items['r2'] = _item(
          id: 'r2',
          startMonth: null,
          onDate: DateTime(2026, 8, 25),
          lastGeneratedMonth: '2026-08',
        );

        final pending = await service.pendingFor(
          '2026-09',
          DateTime(2026, 9, 10),
        );

        expect(pending.map((e) => '${e.item.id}@${e.monthKey}'), [
          'r1@2026-09',
        ]);
      },
    );

    test('sums what was already paid for each entry in its month', () async {
      recurring.items['r1'] = _item(id: 'r1', day: 20, startMonth: '2026-08');
      await expenses.add(
        Expense(
          id: 'a',
          amount: 69,
          categoryId: 'home',
          description: 'Arriendo',
          date: DateTime(2026, 9, 2),
          recurringId: 'r1',
        ),
      );
      await expenses.add(
        Expense(
          id: 'b',
          amount: 31,
          categoryId: 'home',
          description: 'Arriendo',
          date: DateTime(2026, 9, 4),
          recurringId: 'r1',
        ),
      );
      await expenses.add(
        Expense(
          id: 'c',
          amount: 200,
          categoryId: 'home',
          description: 'Arriendo',
          date: DateTime(2026, 8, 20),
          recurringId: 'r1',
        ),
      );
      await expenses.add(
        Expense(
          id: 'd',
          amount: 999,
          categoryId: 'home',
          description: 'Otro',
          date: DateTime(2026, 9, 4),
        ),
      );

      final pending = await service.pendingFor(
        '2026-09',
        DateTime(2026, 9, 10),
      );

      expect(pending.map((e) => e.paid), [200, 100]);
      expect(pending.map((e) => e.remaining), [300, 400]);
    });

    test('remaining never goes below zero', () async {
      recurring.items['r1'] = _item(id: 'r1');
      await expenses.add(
        Expense(
          id: 'a',
          amount: 600,
          categoryId: 'home',
          description: 'Arriendo',
          date: DateTime(2026, 9, 2),
          recurringId: 'r1',
        ),
      );

      final pending = await service.pendingFor(
        '2026-09',
        DateTime(2026, 9, 10),
      );

      expect(pending.single.paid, 600);
      expect(pending.single.remaining, 0);
    });
  });

  group('pay', () {
    test('registers the given amount and marks the month', () async {
      recurring.items['r1'] = _item();

      final expense = await service.pay(
        recurring.items['r1']!,
        '2026-09',
        amount: 480.5,
      );

      final saved = expenses.all.single;
      expect(expense.id, 'rec_r1_2026-09');
      expect(saved.id, 'rec_r1_2026-09');
      expect(saved.amount, 480.5);
      expect(saved.recurringId, 'r1');
      expect(saved.date, DateTime(2026, 9, 5, 9));
      expect(saved.paymentMethod, PaymentMethod.bank);
      expect(saved.categoryId, 'home');
      expect(recurring.items['r1']!.lastGeneratedMonth, '2026-09');
      expect(
        await service.pendingFor('2026-09', DateTime(2026, 9, 10)),
        isEmpty,
      );
    });

    test('uses the given date when provided', () async {
      recurring.items['r1'] = _item();

      await service.pay(
        recurring.items['r1']!,
        '2026-09',
        amount: 500,
        date: DateTime(2026, 9, 7, 18),
      );

      expect(expenses.all.single.date, DateTime(2026, 9, 7, 18));
    });

    test(
      'confirming a previous-month entry registers it in that month',
      () async {
        recurring.items['r1'] = _item(id: 'r1', day: 20, startMonth: '2026-08');
        final overdue = (await service.pendingFor(
          '2026-09',
          DateTime(2026, 9, 10),
        )).first;

        final expense = await service.pay(
          overdue.item,
          overdue.monthKey,
          amount: 500,
        );

        expect(expense.id, 'rec_r1_2026-08');
        expect(expenses.all.single.date, DateTime(2026, 8, 20, 9));
        expect(
          (await service.pendingFor(
            '2026-09',
            DateTime(2026, 9, 10),
          )).map((e) => e.monthKey),
          ['2026-09'],
        );
      },
    );

    test('every payment adds up, even after closing', () async {
      final item = _item();
      recurring.items['r1'] = item;

      await service.pay(item, '2026-09', amount: 500);
      await service.pay(item, '2026-09', amount: 10);

      expect(expenses.all.map((e) => e.amount).toSet(), {500, 10});
    });

    test('a partial payment keeps the entry open with what was paid', () async {
      recurring.items['r1'] = _item();

      await service.pay(
        recurring.items['r1']!,
        '2026-09',
        amount: 69,
        close: false,
      );

      expect(expenses.all.single.amount, 69);
      expect(expenses.all.single.recurringId, 'r1');
      expect(recurring.items['r1']!.lastGeneratedMonth, isNull);
      final pending = await service.pendingFor(
        '2026-09',
        DateTime(2026, 9, 10),
      );
      expect(pending.single.paid, 69);
      expect(pending.single.remaining, 431);
    });

    test('later payments get their own id and can close the entry', () async {
      recurring.items['r1'] = _item();

      await service.pay(
        recurring.items['r1']!,
        '2026-09',
        amount: 69,
        close: false,
      );
      await service.pay(
        recurring.items['r1']!,
        '2026-09',
        amount: 31,
        close: false,
      );
      await service.pay(
        recurring.items['r1']!,
        '2026-09',
        amount: 400,
        close: true,
      );

      expect(expenses.all.map((e) => e.amount).toSet(), {69, 31, 400});
      expect(expenses.all.map((e) => e.id).toSet(), hasLength(3));
      expect(recurring.items['r1']!.lastGeneratedMonth, '2026-09');
      expect(
        await service.pendingFor('2026-09', DateTime(2026, 9, 10)),
        isEmpty,
      );
    });

    test('a new payment id never overwrites an existing one', () async {
      recurring.items['r1'] = _item();
      await service.pay(
        recurring.items['r1']!,
        '2026-09',
        amount: 10,
        close: false,
      );
      await service.pay(
        recurring.items['r1']!,
        '2026-09',
        amount: 20,
        close: false,
      );
      final first = expenses.all.firstWhere((e) => e.amount == 10);
      await expenses.delete(first.id);

      await service.pay(
        recurring.items['r1']!,
        '2026-09',
        amount: 30,
        close: false,
      );

      expect(expenses.all.map((e) => e.amount).toSet(), {20, 30});
    });
  });

  test('reopen makes a closed entry pending again with its payments',
      () async {
    recurring.items['r1'] = _item();
    await service.pay(recurring.items['r1']!, '2026-09', amount: 69);

    await service.reopen(recurring.items['r1']!, '2026-09');

    final pending = await service.pendingFor('2026-09', DateTime(2026, 9, 10));
    expect(pending.single.paid, 69);
    expect(recurring.items['r1']!.lastGeneratedMonth, '2026-08');
  });

  test('skip after partial payments closes the entry keeping them', () async {
    recurring.items['r1'] = _item();
    await service.pay(
      recurring.items['r1']!,
      '2026-09',
      amount: 69,
      close: false,
    );

    await service.skip(recurring.items['r1']!, '2026-09');

    expect(expenses.all.single.amount, 69);
    expect(await service.pendingFor('2026-09', DateTime(2026, 9, 10)), isEmpty);
  });

  test('skip creates no expense and removes it from pending', () async {
    recurring.items['r1'] = _item();

    await service.skip(recurring.items['r1']!, '2026-09');

    expect(expenses.all, isEmpty);
    expect(recurring.items['r1']!.lastGeneratedMonth, '2026-09');
    expect(await service.pendingFor('2026-09', DateTime(2026, 9, 10)), isEmpty);
  });
}

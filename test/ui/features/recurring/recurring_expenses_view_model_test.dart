import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:contador/ui/features/recurring/view_models/recurring_expenses_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../fakes/in_memory_repositories.dart';

const RecurringDraft _rent = (
  amount: 500,
  categoryId: 'home',
  description: 'Arriendo',
  dayOfMonth: 5,
  paymentMethod: PaymentMethod.bank,
  onDate: null,
);

void main() {
  late InMemoryRecurringExpenseRepository repository;
  late int changes;
  late RecurringExpensesViewModel vm;

  setUp(() {
    repository = InMemoryRecurringExpenseRepository();
    changes = 0;
    vm = RecurringExpensesViewModel(
      repository: repository,
      onChanged: () async => changes++,
      clock: () => DateTime(2026, 9, 15),
    );
    vm.load();
  });

  tearDown(() => vm.dispose());

  test('create monthly starts this month even when the day already passed',
      () async {
    await vm.create(_rent);
    await pumpEventQueue();

    final saved = repository.items.values.single;
    expect(saved.startMonth, '2026-09');
    expect(saved.onDate, isNull);
    expect(saved.paymentMethod, PaymentMethod.bank);
    expect(vm.items, hasLength(1));
    expect(changes, 1);
  });

  test('create one-time starts in the month of its date', () async {
    await vm.create((
      amount: 120,
      categoryId: 'health',
      description: 'Dentista',
      dayOfMonth: 12,
      paymentMethod: PaymentMethod.cash,
      onDate: DateTime(2026, 10, 12),
    ));
    await pumpEventQueue();

    final saved = repository.items.values.single;
    expect(saved.startMonth, '2026-10');
    expect(saved.onDate, DateTime(2026, 10, 12));
    expect(saved.isOneTime, isTrue);
  });

  test('monthlyTotal ignores one-time items', () async {
    await vm.create(_rent);
    await vm.create((
      amount: 120,
      categoryId: 'health',
      description: 'Dentista',
      dayOfMonth: 12,
      paymentMethod: null,
      onDate: DateTime(2026, 9, 12),
    ));
    await pumpEventQueue();

    expect(vm.monthlyTotal, 500);
  });

  test('edit keeps id, pause state and generation month', () async {
    repository.items['r1'] = const RecurringExpense(
      id: 'r1',
      amount: 450,
      categoryId: 'home',
      description: 'Arriendo',
      dayOfMonth: 5,
      active: false,
      startMonth: '2026-08',
      lastGeneratedMonth: '2026-08',
    );

    await vm.edit(repository.items['r1']!, _rent);

    final saved = repository.items['r1']!;
    expect(saved.amount, 500);
    expect(saved.active, isFalse);
    expect(saved.startMonth, '2026-08');
    expect(saved.lastGeneratedMonth, '2026-08');
  });

  test('monthlyTotal ignores paused items', () async {
    await vm.create(_rent);
    await vm.create((
      amount: 30,
      categoryId: 'services',
      description: 'Internet',
      dayOfMonth: 20,
      paymentMethod: null,
      onDate: null,
    ));
    await pumpEventQueue();
    expect(vm.monthlyTotal, 530);

    await vm.toggleActive(vm.items.last);
    await pumpEventQueue();

    expect(vm.monthlyTotal, 500);
  });

  test('delete removes the item', () async {
    await vm.create(_rent);
    await pumpEventQueue();

    await vm.delete(vm.items.single);
    await pumpEventQueue();

    expect(vm.items, isEmpty);
    expect(changes, 2);
  });
}

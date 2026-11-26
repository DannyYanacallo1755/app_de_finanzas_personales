import 'package:contador/domain/models/debt.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_closed_exception.dart';
import 'package:contador/domain/models/month_summary.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/use_cases/debt_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/in_memory_repositories.dart';

void main() {
  late InMemoryBudgetRepository budgets;
  late InMemoryExpenseRepository expenses;
  late InMemoryDebtRepository debts;
  late DebtService service;

  setUp(() {
    budgets = InMemoryBudgetRepository();
    expenses = InMemoryExpenseRepository();
    debts = InMemoryDebtRepository();
    service = DebtService(
      debts: debts,
      budgets: budgets,
      expenses: expenses,
      clock: () => DateTime(2026, 12, 15),
    );
    // Meses con datos en la app.
    for (final key in ['2026-09', '2026-10', '2026-11']) {
      budgets.budgets[key] = MonthlyBudget(monthKey: key, totalBudget: 0);
    }
  });

  Future<MonthSummary> summary(String key) async => MonthSummary.from(
    monthKey: key,
    budget: await budgets.getBudget(key),
    expenses: await expenses.getMonth(key),
  );

  Future<Debt> loan({double amount = 500, DateTime? date}) =>
      service.createLoan(
        title: 'Adelanto',
        contactName: 'Banco X',
        amount: amount,
        date: date ?? DateTime(2026, 11, 3),
        method: PaymentMethod.bank,
      );

  Future<Debt> owed({double amount = 20}) async {
    final result = await service.createOwed(
      Expense(
        id: '',
        amount: amount,
        categoryId: 'food',
        description: 'Almuerzo',
        date: DateTime(2026, 11, 5),
      ),
      contactName: 'Juan',
    );
    return result.debt;
  }

  void closeMonth(String key) {
    final b =
        budgets.budgets[key] ?? MonthlyBudget(monthKey: key, totalBudget: 0);
    budgets.budgets[key] = b.copyWith(closed: true);
  }

  group('loan', () {
    test('adds the money to the month and to the method', () async {
      final debt = await loan();

      final s = await summary('2026-11');
      expect(s.debtIn, 500);
      expect(s.balance, 500);
      final b = budgets.budgets['2026-11']!;
      expect(b.availableByMethod(PaymentMethod.bank), 500);
      expect(debts.items[debt.id]!.remaining, 500);
      expect(debts.items[debt.id]!.method, PaymentMethod.bank);
    });

    test('a payment lowers the balance and the debt, not the budget', () async {
      final debt = await loan();
      final paid = await service.pay(
        debt,
        amount: 100,
        date: DateTime(2026, 11, 20),
        method: PaymentMethod.bank,
      );

      expect(paid.remaining, 400);
      final s = await summary('2026-11');
      expect(s.debtOut, 100);
      expect(s.totalSpent, 0);
      expect(s.balance, 400);
    });

    test(
      'paying more than what is left records the excess as interest',
      () async {
        var debt = await loan(amount: 50);
        debt = await service.pay(
          debt,
          amount: 60,
          date: DateTime(2026, 11, 20),
          method: PaymentMethod.cash,
        );

        expect(debt.status, DebtStatus.paid);
        expect(debt.remaining, 0);
        expect(debt.payments.single.interest, 10);
        final s = await summary('2026-11');
        expect(s.debtOut, 50);
        expect(s.spentByCategory['interest'], 10);
        // 50 (préstamo) − 50 (abono) − 10 (intereses).
        expect(s.balance, -10);
        final interest = expenses.all.single;
        expect(interest.debtId, debt.id);
        expect(interest.paymentMethod, PaymentMethod.cash);
        expect(interest.isOnCredit, isFalse);
      },
    );

    test('a payment in another month affects that month', () async {
      final debt = await loan();
      await service.pay(
        debt,
        amount: 100,
        date: DateTime(2026, 12, 2),
        method: PaymentMethod.bank,
      );
      expect((await summary('2026-11')).balance, 500);
      expect((await summary('2026-12')).debtOut, 100);
    });

    test('undoing a payment restores the month and reopens the debt', () async {
      var debt = await loan(amount: 50);
      debt = await service.pay(
        debt,
        amount: 60,
        date: DateTime(2026, 11, 20),
        method: PaymentMethod.cash,
      );
      debt = await service.undoPayment(debt, debt.payments.single.id);

      expect(debt.status, DebtStatus.open);
      expect(debt.payments, isEmpty);
      expect(expenses.all, isEmpty);
      final s = await summary('2026-11');
      expect(s.debtOut, 0);
      expect(s.balance, 50);
    });

    test('editing the amount rewrites the incoming movement', () async {
      final debt = await loan();
      await service.update(debt, debt.copyWith(amount: 700));
      final b = budgets.budgets['2026-11']!;
      expect(b.debtMovements.single.amount, 700);
    });

    test('moving the loan date moves its movement to the new month', () async {
      final debt = await loan();
      await service.update(debt, debt.copyWith(date: DateTime(2026, 10, 30)));
      expect(budgets.budgets['2026-11']!.debtMovements, isEmpty);
      expect(budgets.budgets['2026-10']!.debtMovements.single.amount, 500);
    });

    test('the amount cannot go below what was paid', () async {
      var debt = await loan();
      debt = await service.pay(
        debt,
        amount: 300,
        date: DateTime(2026, 11, 20),
        method: PaymentMethod.bank,
      );
      await expectLater(
        service.update(debt, debt.copyWith(amount: 200)),
        throwsA(isA<DebtAmountBelowPaidException>()),
      );
    });

    test('lowering the amount to what was paid marks it paid', () async {
      var debt = await loan();
      debt = await service.pay(
        debt,
        amount: 300,
        date: DateTime(2026, 11, 20),
        method: PaymentMethod.bank,
      );
      final updated = await service.update(debt, debt.copyWith(amount: 300));
      expect(updated.status, DebtStatus.paid);
    });

    test('deleting removes its movement; blocked with payments', () async {
      final debt = await loan();
      await service.delete(debt);
      expect(debts.items, isEmpty);
      expect(budgets.budgets['2026-11']!.debtMovements, isEmpty);

      var other = await loan();
      other = await service.pay(
        other,
        amount: 10,
        date: DateTime(2026, 11, 20),
        method: PaymentMethod.bank,
      );
      await expectLater(
        service.delete(other),
        throwsA(isA<DebtHasPaymentsException>()),
      );
    });

    test('forgiving closes it without moving money', () async {
      final debt = await loan();
      final forgiven = await service.forgive(debt);
      expect(forgiven.status, DebtStatus.forgiven);
      expect((await summary('2026-11')).balance, 500);
      final reopened = await service.reopen(forgiven);
      expect(reopened.status, DebtStatus.open);
    });
  });

  group('owed expense', () {
    test('counts in the budget but not in the balance until paid', () async {
      final debt = await owed();

      final expense = expenses.all.single;
      expect(expense.isOnCredit, isTrue);
      expect(expense.debtId, debt.id);
      expect(debt.expenseId, expense.id);
      var s = await summary('2026-11');
      expect(s.totalSpent, 20);
      expect(s.spentByCategory['food'], 20);
      expect(s.balance, 0);

      await service.pay(
        debt,
        amount: 20,
        date: DateTime(2026, 11, 8),
        method: PaymentMethod.cash,
      );
      s = await summary('2026-11');
      // Sigue siendo un solo gasto de 20; ahora salió el dinero.
      expect(s.totalSpent, 20);
      expect(s.balance, -20);
      expect(debts.items[debt.id]!.status, DebtStatus.paid);
    });

    test('editing the expense amount updates the debt', () async {
      final debt = await owed();
      final previous = expenses.all.single;
      final updated = await service.onExpenseEdited(
        previous,
        previous.copyWith(amount: 35),
      );
      expect(updated.debtId, debt.id);
      expect(debts.items[debt.id]!.amount, 35);
    });

    test('switching the expense to cash deletes the debt', () async {
      final debt = await owed();
      final previous = expenses.all.single;
      final updated = await service.onExpenseEdited(
        previous,
        Expense(
          id: previous.id,
          amount: 20,
          categoryId: 'food',
          description: 'Almuerzo',
          date: previous.date,
          paymentMethod: PaymentMethod.cash,
          debtId: previous.debtId,
        ),
      );
      expect(updated.debtId, isNull);
      expect(debts.items.containsKey(debt.id), isFalse);
    });

    test('switching or deleting is blocked once it has payments', () async {
      final debt = await owed();
      await service.pay(
        debt,
        amount: 5,
        date: DateTime(2026, 11, 8),
        method: PaymentMethod.cash,
      );
      final expense = expenses.all.firstWhere((e) => e.isOnCredit);
      await expectLater(
        service.onExpenseDeleted(expense),
        throwsA(isA<DebtHasPaymentsException>()),
      );
      await expectLater(
        service.onExpenseEdited(
          expense,
          Expense(
            id: expense.id,
            amount: 20,
            categoryId: 'food',
            description: '',
            date: expense.date,
            paymentMethod: PaymentMethod.bank,
            debtId: expense.debtId,
          ),
        ),
        throwsA(isA<DebtHasPaymentsException>()),
      );
    });

    test('an existing expense can become owed', () async {
      final expense = Expense(
        id: 'e9',
        amount: 40,
        categoryId: 'food',
        description: 'Cena',
        date: DateTime(2026, 11, 9),
        paymentMethod: PaymentMethod.cash,
      );
      await expenses.add(expense);
      final result = await service.createOwed(
        expense,
        contactName: 'Ana',
        saveExpense: false,
      );
      expect(result.expense.id, 'e9');
      expect(result.expense.isOnCredit, isTrue);
      expect(result.debt.expenseId, 'e9');
      expect(result.debt.title, 'Cena');
    });

    test('interest expenses cannot be edited from the expense', () async {
      var debt = await loan(amount: 10);
      debt = await service.pay(
        debt,
        amount: 15,
        date: DateTime(2026, 11, 20),
        method: PaymentMethod.cash,
      );
      final interest = expenses.all.single;
      await expectLater(
        service.onExpenseDeleted(interest),
        throwsA(isA<DebtLinkedExpenseException>()),
      );
    });

    test('deleting the debt can delete its expense', () async {
      final debt = await owed();
      await service.delete(debt, deleteExpense: true);
      expect(expenses.all, isEmpty);
      expect(debts.items, isEmpty);
    });

    test('deleting the debt can keep the expense as a normal one', () async {
      final debt = await owed();
      await service.delete(debt, deleteExpense: false);
      final expense = expenses.all.single;
      expect(expense.debtId, isNull);
      expect(expense.isOnCredit, isFalse);
    });

    test('deleting the expense without payments deletes the debt', () async {
      final debt = await owed();
      await service.onExpenseDeleted(expenses.all.single);
      expect(debts.items.containsKey(debt.id), isFalse);
    });
  });

  group('closed months', () {
    test('no loan, payment, undo or delete in a closed month', () async {
      closeMonth('2026-10');
      await expectLater(
        loan(date: DateTime(2026, 10, 3)),
        throwsA(isA<MonthClosedException>()),
      );

      final debt = await loan();
      await expectLater(
        service.pay(
          debt,
          amount: 10,
          date: DateTime(2026, 10, 20),
          method: PaymentMethod.bank,
        ),
        throwsA(isA<MonthClosedException>()),
      );

      final paid = await service.pay(
        debt,
        amount: 10,
        date: DateTime(2026, 11, 20),
        method: PaymentMethod.bank,
      );
      closeMonth('2026-11');
      await expectLater(
        service.undoPayment(paid, paid.payments.single.id),
        throwsA(isA<MonthClosedException>()),
      );
      expect(debts.items[debt.id]!.payments, hasLength(1));
    });

    test('a debt from a closed month can still be paid now', () async {
      final debt = await loan(date: DateTime(2026, 10, 3));
      closeMonth('2026-10');
      final paid = await service.pay(
        debt,
        amount: 100,
        date: DateTime(2026, 11, 2),
        method: PaymentMethod.bank,
      );
      expect(paid.remaining, 400);
    });
  });

  group('validation', () {
    test('payments must be positive and the debt open', () async {
      final debt = await loan();
      await expectLater(
        service.pay(
          debt,
          amount: 0,
          date: DateTime(2026, 11, 20),
          method: PaymentMethod.bank,
        ),
        throwsA(isA<ArgumentError>()),
      );
      final forgiven = await service.forgive(debt);
      await expectLater(
        service.pay(
          forgiven,
          amount: 10,
          date: DateTime(2026, 11, 20),
          method: PaymentMethod.bank,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('loans need a positive amount', () async {
      await expectLater(loan(amount: 0), throwsA(isA<ArgumentError>()));
    });
  });

  group('installments', () {
    Debt withPlan({List<DebtPayment> payments = const [], DateTime? date}) =>
        Debt(
          id: 'd1',
          kind: DebtKind.loan,
          title: 'Préstamo',
          amount: 1000,
          date: date ?? DateTime(2026, 9, 1),
          method: PaymentMethod.bank,
          installment: const Installment(amount: 100, dayOfMonth: 5),
          payments: payments,
        );

    DebtPayment p(double amount, DateTime date) => DebtPayment(
      amount: amount,
      principal: amount,
      date: date,
      method: PaymentMethod.bank,
    );

    test('this month and an uncovered previous month', () {
      final dues = DebtService.dueInstallments(
        [
          withPlan(payments: [p(100, DateTime(2026, 9, 5))]),
        ],
        '2026-11',
        DateTime(2026, 11, 26),
      );
      expect(dues.map((d) => (d.monthKey, d.amount, d.isDue)), [
        ('2026-10', 100.0, true),
        ('2026-11', 100.0, true),
      ]);
    });

    test('payments this month cover the overdue one first', () {
      final dues = DebtService.dueInstallments(
        [
          withPlan(payments: [p(150, DateTime(2026, 11, 2))]),
        ],
        '2026-11',
        DateTime(2026, 11, 26),
      );
      expect(dues.single.monthKey, '2026-11');
      expect(dues.single.amount, 50);
    });

    test('never asks for more than what is left', () {
      final debt = withPlan(payments: [p(960, DateTime(2026, 10, 5))]);
      final dues = DebtService.dueInstallments(
        [debt],
        '2026-11',
        DateTime(2026, 11, 2),
      );
      expect(dues.single.amount, 40);
      expect(dues.single.isDue, isFalse);
      expect(dues.single.date, DateTime(2026, 11, 5));
    });

    test('a debt created after this month\'s day starts next month', () {
      final dues = DebtService.dueInstallments(
        [withPlan(date: DateTime(2026, 11, 10))],
        '2026-11',
        DateTime(2026, 11, 26),
      );
      expect(dues, isEmpty);
    });

    test('day 31 falls on the last day of a short month', () {
      final debt = Debt(
        id: 'd1',
        kind: DebtKind.loan,
        title: 'x',
        amount: 100,
        date: DateTime(2026, 1, 1),
        method: PaymentMethod.bank,
        installment: const Installment(amount: 10, dayOfMonth: 31),
        payments: [
          DebtPayment(
            amount: 10,
            principal: 10,
            date: DateTime(2026, 1, 31),
            method: PaymentMethod.bank,
          ),
        ],
      );
      final dues = DebtService.dueInstallments(
        [debt],
        '2026-02',
        DateTime(2026, 2, 10),
      );
      expect(dues.single.date, DateTime(2026, 2, 28));
    });
  });

  group('review fixes', () {
    test('no loan in a past month the app has no data for', () async {
      await expectLater(
        loan(date: DateTime(2026, 8, 3)),
        throwsA(isA<MonthNotStartedException>()),
      );
      expect(budgets.budgets.containsKey('2026-08'), isFalse);
    });

    test('a loan in the current month without data creates it', () async {
      await loan(date: DateTime(2026, 12, 3));
      expect(budgets.budgets['2026-12']!.debtMovements, hasLength(1));
    });

    test('a stale debt does not drop an earlier payment', () async {
      final debt = await loan();
      await service.pay(
        debt,
        amount: 100,
        date: DateTime(2026, 11, 20),
        method: PaymentMethod.bank,
      );
      // La UI aún tiene la versión sin el primer abono.
      final updated = await service.pay(
        debt,
        amount: 50,
        date: DateTime(2026, 11, 21),
        method: PaymentMethod.bank,
      );
      expect(updated.payments, hasLength(2));
      expect(updated.remaining, 350);
    });

    test('a stale debt cannot be deleted once it has payments', () async {
      final debt = await loan();
      await service.pay(
        debt,
        amount: 10,
        date: DateTime(2026, 11, 20),
        method: PaymentMethod.bank,
      );
      await expectLater(
        service.delete(debt),
        throwsA(isA<DebtHasPaymentsException>()),
      );
    });

    test('editing with a stale debt keeps its payments', () async {
      final debt = await loan();
      await service.pay(
        debt,
        amount: 100,
        date: DateTime(2026, 11, 20),
        method: PaymentMethod.bank,
      );
      final edited = await service.update(debt, debt.copyWith(note: 'x'));
      expect(edited.payments, hasLength(1));
      expect(edited.note, 'x');
    });

    test('undoing a payment that no longer exists does nothing', () async {
      final debt = await loan();
      final same = await service.undoPayment(debt, 'missing');
      expect(same.payments, isEmpty);
    });
  });
}

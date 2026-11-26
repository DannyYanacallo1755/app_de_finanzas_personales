import 'package:contador/domain/models/contact.dart';
import 'package:contador/domain/models/debt.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/in_memory_repositories.dart';

void main() {
  late InMemoryBudgetRepository budgets;
  late InMemoryExpenseRepository expenses;
  late InMemoryDebtRepository debts;
  late InMemoryContactRepository contacts;
  late AppProvider app;

  setUp(() async {
    budgets = InMemoryBudgetRepository();
    expenses = InMemoryExpenseRepository();
    debts = InMemoryDebtRepository();
    contacts = InMemoryContactRepository();
    DateTime clock() => DateTime(2026, 11, 26, 10);
    budgets.budgets['2026-11'] = MonthlyBudget(
      monthKey: '2026-11',
      income: 1000,
      incomeCash: 200,
      incomeBank: 800,
      splitIncome: true,
      totalBudget: 600,
    );
    app = AppProvider(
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
    await app.init();
    await pumpEventQueue();
  });

  tearDown(() => app.dispose());

  test('a loan raises the balance and the bank, and is listed', () async {
    final contact = await app.saveContact(
      const Contact(id: '', name: 'Banco X', kind: ContactKind.bank),
    );
    await app.createLoan(
      title: 'Adelanto',
      contact: contact,
      amount: 300,
      date: DateTime(2026, 11, 10),
      method: PaymentMethod.bank,
    );
    await pumpEventQueue();

    expect(app.balance, 1300);
    expect(app.remainingByMethod(PaymentMethod.bank), 1100);
    expect(app.openDebts.single.contactName, 'Banco X');
    expect(app.totalOwed, 300);
    expect(app.debtMovements.single.amount, 300);
  });

  test('an owed expense counts in the budget but not in the balance', () async {
    await app.addOwedExpense(
      Expense(
        id: '',
        amount: 25,
        categoryId: 'food',
        description: 'Almuerzo',
        date: DateTime(2026, 11, 12),
      ),
    );
    await pumpEventQueue();

    expect(app.totalSpent, 25);
    expect(app.balance, 1000);
    expect(app.totalOwed, 25);

    await app.payDebt(
      app.openDebts.single,
      amount: 25,
      date: DateTime(2026, 11, 20),
      method: PaymentMethod.cash,
    );
    await pumpEventQueue();
    expect(app.balance, 975);
    expect(app.totalSpent, 25);
    expect(app.remainingByMethod(PaymentMethod.cash), 175);
    expect(app.openDebts, isEmpty);
  });

  test('editing the owed expense to cash removes the debt', () async {
    await app.addOwedExpense(
      Expense(
        id: '',
        amount: 25,
        categoryId: 'food',
        description: 'Almuerzo',
        date: DateTime(2026, 11, 12),
      ),
    );
    await pumpEventQueue();
    final expense = expenses.all.single;
    await app.updateExpense(
      expense,
      Expense(
        id: expense.id,
        amount: 25,
        categoryId: 'food',
        description: 'Almuerzo',
        date: expense.date,
        paymentMethod: PaymentMethod.cash,
        debtId: expense.debtId,
      ),
    );
    await pumpEventQueue();

    expect(app.debts, isEmpty);
    expect(expenses.all.single.debtId, isNull);
    expect(app.balance, 975);
  });

  test('a cash expense can be converted to owed', () async {
    await app.addExpense(
      Expense(
        id: '',
        amount: 40,
        categoryId: 'food',
        description: 'Cena',
        date: DateTime(2026, 11, 12),
        paymentMethod: PaymentMethod.cash,
      ),
    );
    final expense = expenses.all.single;
    await app.convertExpenseToOwed(
      expense,
      Expense(
        id: expense.id,
        amount: 40,
        categoryId: 'food',
        description: 'Cena',
        date: expense.date,
      ),
      dueDate: DateTime(2026, 12, 1),
    );
    await pumpEventQueue();

    expect(expenses.all.single.isOnCredit, isTrue);
    expect(app.openDebts.single.dueDate, DateTime(2026, 12, 1));
    expect(app.balance, 1000);
  });

  test('deleting an owed expense with payments is blocked', () async {
    await app.addOwedExpense(
      Expense(
        id: '',
        amount: 25,
        categoryId: 'food',
        description: 'Almuerzo',
        date: DateTime(2026, 11, 12),
      ),
    );
    await pumpEventQueue();
    await app.payDebt(
      app.openDebts.single,
      amount: 10,
      date: DateTime(2026, 11, 20),
      method: PaymentMethod.cash,
    );
    await pumpEventQueue();
    final expense = expenses.all.firstWhere((e) => e.isOnCredit);

    await expectLater(
      app.deleteExpense(expense),
      throwsA(isA<DebtHasPaymentsException>()),
    );
    expect(expenses.all.where((e) => e.isOnCredit), hasLength(1));
  });

  test('a contact with open debts cannot be deleted', () async {
    final contact = await app.saveContact(const Contact(id: '', name: 'Ana'));
    await app.createLoan(
      title: 'Préstamo',
      contact: contact,
      amount: 50,
      date: DateTime(2026, 11, 10),
      method: PaymentMethod.cash,
    );
    await pumpEventQueue();
    await expectLater(
      app.deleteContact(contact),
      throwsA(isA<ContactInUseException>()),
    );
  });

  test('renaming a contact updates the name on its debts', () async {
    final contact = await app.saveContact(const Contact(id: '', name: 'Ana'));
    await app.createLoan(
      title: 'Préstamo',
      contact: contact,
      amount: 50,
      date: DateTime(2026, 11, 10),
      method: PaymentMethod.cash,
    );
    await pumpEventQueue();
    await app.saveContact(contact.copyWith(name: 'Ana María'));
    await pumpEventQueue();
    expect(app.openDebts.single.contactName, 'Ana María');
  });

  test('installments show up as due this month', () async {
    budgets.budgets['2026-09'] = MonthlyBudget(
      monthKey: '2026-09',
      totalBudget: 0,
    );
    await app.createLoan(
      title: 'Préstamo',
      amount: 1000,
      date: DateTime(2026, 9, 1),
      method: PaymentMethod.bank,
      installment: const Installment(amount: 100, dayOfMonth: 5),
    );
    await pumpEventQueue();
    expect(app.dueInstallments.map((d) => d.monthKey), ['2026-10', '2026-11']);
  });
}

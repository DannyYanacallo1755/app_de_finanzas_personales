import 'package:contador/domain/models/contact.dart';
import 'package:contador/domain/models/debt.dart';
import 'package:contador/domain/models/debt_movement.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_summary.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:flutter_test/flutter_test.dart';

Debt _loan({List<DebtPayment> payments = const [], DateTime? due}) => Debt(
  id: 'd1',
  kind: DebtKind.loan,
  title: 'Adelanto',
  amount: 500,
  date: DateTime(2026, 11, 3),
  dueDate: due,
  method: PaymentMethod.bank,
  payments: payments,
);

void main() {
  group('MonthSummary with debts', () {
    test('loans add, payments subtract, on-credit spending does not', () {
      final budget = MonthlyBudget(
        monthKey: '2026-11',
        income: 1000,
        totalBudget: 0,
        debtMovements: [
          DebtMovement(
            debtId: 'd1',
            amount: 500,
            method: PaymentMethod.bank,
            date: DateTime(2026, 11, 3),
            label: 'Préstamo',
          ),
          DebtMovement(
            debtId: 'd1',
            amount: -100,
            method: PaymentMethod.bank,
            date: DateTime(2026, 11, 20),
            label: 'Abono',
          ),
        ],
      );
      final expenses = [
        Expense(
          id: 'e1',
          amount: 200,
          categoryId: 'home',
          description: '',
          date: DateTime(2026, 11, 4),
          paymentMethod: PaymentMethod.bank,
        ),
        Expense(
          id: 'debt_d2',
          amount: 20,
          categoryId: 'food',
          description: 'Almuerzo',
          date: DateTime(2026, 11, 5),
          debtId: 'd2',
        ),
      ];

      final summary = MonthSummary.from(
        monthKey: '2026-11',
        budget: budget,
        expenses: expenses,
      );

      // El presupuesto ve los dos gastos.
      expect(summary.totalSpent, 220);
      expect(summary.spentByCategory['food'], 20);
      expect(summary.spentOnCredit, 20);
      expect(summary.debtIn, 500);
      expect(summary.debtOut, 100);
      // 1000 + 500 − 100 − 200 (los 20 a deber no han salido).
      expect(summary.balance, 1200);
    });

    test('availableByMethod includes debt movements', () {
      final budget = MonthlyBudget(
        monthKey: '2026-11',
        totalBudget: 0,
        debtMovements: [
          DebtMovement(
            debtId: 'd1',
            amount: 300,
            method: PaymentMethod.cash,
            date: DateTime(2026, 11, 1),
            label: 'Préstamo',
          ),
          DebtMovement(
            debtId: 'd1',
            amount: -50,
            method: PaymentMethod.bank,
            date: DateTime(2026, 11, 2),
            label: 'Abono',
          ),
        ],
      );
      expect(budget.availableByMethod(PaymentMethod.cash), 300);
      expect(budget.availableByMethod(PaymentMethod.bank), -50);
      expect(budget.hasMethodBreakdown, isTrue);
    });

    test('withConfigFrom keeps the debt movements', () {
      final stored = MonthlyBudget(
        monthKey: '2026-11',
        totalBudget: 0,
        debtMovements: [
          DebtMovement(
            debtId: 'd1',
            amount: 300,
            method: PaymentMethod.cash,
            date: DateTime(2026, 11, 1),
            label: 'Préstamo',
          ),
        ],
      );
      final edited = stored.withConfigFrom(
        MonthlyBudget(monthKey: '2026-11', totalBudget: 900),
      );
      expect(edited.debtMovements, hasLength(1));
      expect(edited.totalBudget, 900);
    });
  });

  group('Debt', () {
    test('remaining and progress follow the principal paid', () {
      final debt = _loan(
        payments: [
          DebtPayment(
            amount: 120,
            principal: 100,
            date: DateTime(2026, 11, 20),
            method: PaymentMethod.bank,
          ),
        ],
      );
      expect(debt.paid, 100);
      expect(debt.remaining, 400);
      expect(debt.progress, closeTo(0.2, 1e-9));
      expect(debt.payments.single.interest, 20);
      expect(debt.paidInMonth('2026-11'), 120);
      expect(debt.paidInMonth('2026-12'), 0);
    });

    test('isOverdue only after the due date with something left', () {
      final debt = _loan(due: DateTime(2026, 11, 25));
      expect(debt.isOverdue(DateTime(2026, 11, 25, 23)), isFalse);
      expect(debt.isOverdue(DateTime(2026, 11, 26)), isTrue);
      expect(
        debt.copyWith(status: DebtStatus.paid).isOverdue(DateTime(2026, 12)),
        isFalse,
      );
    });

    test('round-trips through its map', () {
      final debt =
          _loan(
            due: DateTime(2026, 12, 31),
            payments: [
              DebtPayment(
                id: 'p1',
                amount: 50,
                principal: 50,
                date: DateTime(2026, 11, 20),
                method: PaymentMethod.cash,
              ),
            ],
          ).copyWith(
            contactId: 'c1',
            contactName: 'Banco X',
            installment: const Installment(amount: 85, dayOfMonth: 5),
          );
      final copy = Debt.fromMap('d1', debt.toMap());
      expect(copy.kind, DebtKind.loan);
      expect(copy.contactName, 'Banco X');
      expect(copy.dueDate, DateTime(2026, 12, 31));
      expect(copy.installment!.amount, 85);
      expect(copy.payments.single.id, 'p1');
      expect(copy.payments.single.method, PaymentMethod.cash);
      expect(copy.method, PaymentMethod.bank);
    });

    test('old data without new fields reads with defaults', () {
      final budget = MonthlyBudget.fromMap('2026-01', {'totalBudget': 10});
      expect(budget.debtMovements, isEmpty);
      final expense = Expense(
        id: 'x',
        amount: 1,
        categoryId: 'food',
        description: '',
        date: DateTime(2026),
      );
      expect(expense.isOnCredit, isFalse);
    });
  });

  test('Contact round-trips with its accounts', () {
    final contact = Contact(
      id: 'c1',
      name: 'Juan',
      kind: ContactKind.person,
      accounts: [
        BankAccount(
          bank: 'Pichincha',
          type: AccountType.checking,
          number: '2201234567',
          idNumber: '1712345678',
        ),
      ],
    );
    final copy = Contact.fromMap('c1', contact.toMap());
    expect(copy.name, 'Juan');
    expect(copy.accounts.single.bank, 'Pichincha');
    expect(copy.accounts.single.type, AccountType.checking);
    expect(copy.accounts.single.idNumber, '1712345678');
  });
}

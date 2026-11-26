import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/debt_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/category.dart';
import 'package:contador/domain/models/debt.dart';
import 'package:contador/domain/models/debt_movement.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/ids.dart';
import 'package:contador/domain/models/money.dart';
import 'package:contador/domain/models/month_closed_exception.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/payment_method.dart';

/// La deuda ya tiene abonos: no se puede borrar ni convertir su gasto.
class DebtHasPaymentsException implements Exception {
  const DebtHasPaymentsException();

  static const message =
      'Esta deuda ya tiene abonos. Deshazlos primero desde la deuda.';
}

/// El monto nuevo de la deuda es menor a lo que ya se abonó.
class DebtAmountBelowPaidException implements Exception {
  const DebtAmountBelowPaidException(this.paid);

  final double paid;
}

/// Gasto de intereses de un abono: se cambia deshaciendo el abono.
class DebtLinkedExpenseException implements Exception {
  const DebtLinkedExpenseException();

  static const message =
      'Este gasto son intereses de un abono. Deshaz el abono desde la deuda.';
}

/// La fecha cae en un mes pasado que la app no tiene registrado: el dinero
/// quedaría fuera de la cadena de saldos.
class MonthNotStartedException implements Exception {
  const MonthNotStartedException(this.monthKey);

  final String monthKey;

  static const message =
      'Ese mes no tiene datos en la app. Usa una fecha de un mes que ya '
      'registraste o del mes actual.';
}

/// Cuota pendiente de una deuda en un mes, para "Por pagar".
typedef DebtDue = ({
  Debt debt,
  String monthKey,
  DateTime date,
  double amount,
  bool isDue,
});

/// Reglas de las deudas: registra préstamos y gastos que debo, abonos (con
/// intereses si se paga de más), y mantiene en el mes el dinero que entra o
/// sale ([MonthlyBudget.debtMovements]). Nada que caiga en un mes cerrado se
/// puede cambiar ([MonthClosedException]).
///
/// Escribe primero el mes y luego la deuda, como el resto de la app
/// (Firestore aplica cada escritura en la caché al instante).
class DebtService {
  DebtService({
    required DebtRepository debts,
    required BudgetRepository budgets,
    required ExpenseRepository expenses,
    DateTime Function()? clock,
  }) : _debts = debts,
       _budgets = budgets,
       _expenses = expenses,
       _clock = clock ?? DateTime.now;

  final DebtRepository _debts;
  final BudgetRepository _budgets;
  final ExpenseRepository _expenses;
  final DateTime Function() _clock;

  /// La versión guardada de [debt] (la de la UI puede estar desactualizada).
  Future<Debt> _fresh(Debt debt) async => await _debts.get(debt.id) ?? debt;

  // ─── Crear ────────────────────────────────────────────────────────────────

  /// Me prestaron [amount]: entra a [method] en el mes de [date].
  Future<Debt> createLoan({
    required String title,
    String? contactId,
    String? contactName,
    required double amount,
    required DateTime date,
    required PaymentMethod method,
    DateTime? dueDate,
    Installment? installment,
    String? note,
  }) async {
    _checkAmount(amount);
    final debt = Debt(
      id: newId(),
      kind: DebtKind.loan,
      title: title,
      contactId: contactId,
      contactName: contactName,
      amount: Money.round(amount),
      date: date,
      dueDate: dueDate,
      method: method,
      installment: installment,
      note: note,
    );
    await _editMonth(
      MonthKey.of(date),
      (b) => b.copyWith(debtMovements: [...b.debtMovements, _incoming(debt)]),
    );
    await _debts.save(debt);
    return debt;
  }

  /// Alguien pagó [expense] por mí: el gasto queda sin método (no sale
  /// dinero) y ligado a una deuda nueva. Con [saveExpense] en `false` no se
  /// guarda el gasto (lo guarda quien llama, p. ej. al editar uno existente).
  Future<({Debt debt, Expense expense})> createOwed(
    Expense expense, {
    String? contactId,
    String? contactName,
    DateTime? dueDate,
    Installment? installment,
    String? note,
    bool saveExpense = true,
  }) async {
    _checkAmount(expense.amount);
    await _ensureOpen(MonthKey.of(expense.date));
    final id = newId();
    final linked = Expense(
      id: expense.id.isEmpty ? 'debt_$id' : expense.id,
      amount: expense.amount,
      categoryId: expense.categoryId,
      description: expense.description,
      date: expense.date,
      recurringId: expense.recurringId,
      debtId: id,
    );
    final description = expense.description.trim();
    final debt = Debt(
      id: id,
      kind: DebtKind.owed,
      title: description.isEmpty
          ? Category.findById(expense.categoryId).name
          : description,
      contactId: contactId,
      contactName: contactName,
      amount: Money.round(expense.amount),
      date: expense.date,
      dueDate: dueDate,
      expenseId: linked.id,
      installment: installment,
      note: note,
    );
    if (saveExpense) await _expenses.add(linked);
    await _debts.save(debt);
    return (debt: debt, expense: linked);
  }

  // ─── Abonos ───────────────────────────────────────────────────────────────

  /// Abona [amount] desde [method] en [date]. Lo que pase de lo que falta se
  /// registra como gasto en "Intereses". Devuelve la deuda actualizada.
  Future<Debt> pay(
    Debt debt, {
    required double amount,
    required DateTime date,
    required PaymentMethod method,
  }) async {
    _checkAmount(amount);
    debt = await _fresh(debt);
    if (!debt.isOpen) throw StateError('La deuda ya está cerrada.');
    final key = MonthKey.of(date);
    await _ensureOpen(key);

    final total = Money.round(amount);
    final principal = total < debt.remaining ? total : debt.remaining;
    final payment = DebtPayment(
      amount: total,
      principal: principal,
      date: date,
      method: method,
    );
    if (principal > 0) {
      await _editMonth(
        key,
        (b) => b.copyWith(
          debtMovements: [
            ...b.debtMovements,
            DebtMovement(
              debtId: debt.id,
              paymentId: payment.id,
              amount: -principal,
              method: method,
              date: date,
              label: _label('Abono', debt),
            ),
          ],
        ),
      );
    }
    if (payment.interest > 0) {
      await _expenses.add(
        Expense(
          id: payment.interestExpenseId,
          amount: payment.interest,
          categoryId: 'interest',
          description: 'Intereses · ${debt.title}',
          date: date,
          paymentMethod: method,
          debtId: debt.id,
        ),
      );
    }
    final payments = [...debt.payments, payment];
    final updated = _withStatus(debt.copyWith(payments: payments));
    await _debts.save(updated);
    return updated;
  }

  /// Deshace el abono [paymentId]: quita su movimiento y sus intereses, y la
  /// deuda vuelve a abrirse si había quedado pagada.
  Future<Debt> undoPayment(Debt debt, String paymentId) async {
    debt = await _fresh(debt);
    DebtPayment? payment;
    for (final p in debt.payments) {
      if (p.id == paymentId) payment = p;
    }
    // Ya se deshizo (p. ej. desde otro dispositivo): nada que hacer.
    if (payment == null) return debt;
    final key = MonthKey.of(payment.date);
    await _ensureOpen(key);
    await _editMonth(
      key,
      (b) => b.copyWith(
        debtMovements: [
          for (final m in b.debtMovements)
            if (m.paymentId != paymentId) m,
        ],
      ),
    );
    if (payment.interest > 0) {
      await _expenses.delete(payment.interestExpenseId);
    }
    final payments = [
      for (final p in debt.payments)
        if (p.id != paymentId) p,
    ];
    var updated = debt.copyWith(payments: payments);
    if (updated.status == DebtStatus.paid) {
      updated = updated.copyWith(status: DebtStatus.open, clearClosedAt: true);
    }
    await _debts.save(updated);
    return updated;
  }

  // ─── Editar / cerrar / borrar ─────────────────────────────────────────────

  /// Guarda los cambios de [updated] (sobre [previous]). En un préstamo,
  /// cambiar monto, método o fecha reescribe su entrada de dinero; en un
  /// gasto que debo, el monto y la fecha se copian a su gasto.
  Future<Debt> update(Debt previous, Debt updated) async {
    // Lo que cambia la UI son los datos de la deuda; los abonos y el estado
    // se toman de lo guardado.
    previous = await _fresh(previous);
    updated = updated.copyWith(
      payments: previous.payments,
      status: previous.status,
      closedAt: previous.closedAt,
    );
    _checkAmount(updated.amount);
    if (updated.amount + 0.005 < previous.paid) {
      throw DebtAmountBelowPaidException(previous.paid);
    }
    final moneyChanged =
        !Money.isZero(previous.amount - updated.amount) ||
        previous.method != updated.method ||
        MonthKey.of(previous.date) != MonthKey.of(updated.date) ||
        previous.date != updated.date;

    if (previous.kind == DebtKind.loan && moneyChanged) {
      final oldKey = MonthKey.of(previous.date);
      final newKey = MonthKey.of(updated.date);
      await _ensureOpen(oldKey);
      await _ensureOpen(newKey);
      await _editMonth(
        oldKey,
        (b) => b.copyWith(
          debtMovements: [
            for (final m in b.debtMovements)
              if (!(m.debtId == previous.id && m.paymentId == null)) m,
          ],
        ),
      );
      await _editMonth(
        newKey,
        (b) =>
            b.copyWith(debtMovements: [...b.debtMovements, _incoming(updated)]),
      );
    } else if (previous.kind == DebtKind.owed && moneyChanged) {
      final expenseId = previous.expenseId;
      if (expenseId != null) {
        await _ensureOpen(MonthKey.of(previous.date));
        await _ensureOpen(MonthKey.of(updated.date));
        final expense = await _findExpense(expenseId, previous.date);
        if (expense != null) {
          await _expenses.update(
            expense.copyWith(amount: updated.amount, date: updated.date),
          );
        }
      }
    }
    final result = _withStatus(updated);
    await _debts.save(result);
    return result;
  }

  /// Me la perdonaron: se cierra sin mover dinero.
  Future<Debt> forgive(Debt debt) async {
    debt = await _fresh(debt);
    final updated = debt.copyWith(
      status: DebtStatus.forgiven,
      closedAt: DateTime.now(),
    );
    await _debts.save(updated);
    return updated;
  }

  /// Vuelve a abrir una deuda perdonada.
  Future<Debt> reopen(Debt debt) async {
    debt = await _fresh(debt);
    final updated = _withStatus(
      debt.copyWith(status: DebtStatus.open, clearClosedAt: true),
    );
    await _debts.save(updated);
    return updated;
  }

  /// Borra una deuda sin abonos. Un préstamo quita su entrada de dinero; un
  /// gasto que debo borra su gasto ([deleteExpense]) o lo deja como gasto
  /// normal sin método.
  Future<void> delete(Debt debt, {bool deleteExpense = true}) async {
    debt = await _fresh(debt);
    if (debt.payments.isNotEmpty) throw const DebtHasPaymentsException();
    final key = MonthKey.of(debt.date);
    if (debt.kind == DebtKind.loan) {
      await _ensureOpen(key);
      await _editMonth(
        key,
        (b) => b.copyWith(
          debtMovements: [
            for (final m in b.debtMovements)
              if (m.debtId != debt.id) m,
          ],
        ),
      );
    } else {
      final expenseId = debt.expenseId;
      if (expenseId != null) {
        await _ensureOpen(key);
        if (deleteExpense) {
          await _expenses.delete(expenseId);
        } else {
          final expense = await _findExpense(expenseId, debt.date);
          if (expense != null) {
            await _expenses.update(_unlinked(expense, expense.paymentMethod));
          }
        }
      }
    }
    await _debts.delete(debt.id);
  }

  // ─── Gastos ligados ───────────────────────────────────────────────────────

  /// Antes de guardar la edición de un gasto ligado a una deuda. Devuelve el
  /// gasto a guardar: sigue a deber → actualiza la deuda; pasó a efectivo o
  /// banco → se borra la deuda (se pagó en el momento). Los gastos de
  /// intereses no se editan aquí.
  Future<Expense> onExpenseEdited(Expense previous, Expense updated) async {
    final debtId = previous.debtId;
    if (debtId == null) return updated;
    if (!previous.isOnCredit) throw const DebtLinkedExpenseException();
    final debt = await _debts.get(debtId);
    if (debt == null) return _unlinked(updated, updated.paymentMethod);

    if (updated.paymentMethod == null) {
      if (updated.amount + 0.005 < debt.paid) {
        throw DebtAmountBelowPaidException(debt.paid);
      }
      final title = updated.description.trim();
      await _debts.save(
        _withStatus(
          debt.copyWith(
            amount: Money.round(updated.amount),
            date: updated.date,
            title: title.isEmpty ? null : title,
          ),
        ),
      );
      return Expense(
        id: updated.id,
        amount: updated.amount,
        categoryId: updated.categoryId,
        description: updated.description,
        date: updated.date,
        recurringId: updated.recurringId,
        debtId: debtId,
      );
    }
    if (debt.payments.isNotEmpty) throw const DebtHasPaymentsException();
    await _debts.delete(debt.id);
    return _unlinked(updated, updated.paymentMethod);
  }

  /// Antes de borrar un gasto: si es a deber sin abonos, borra su deuda; con
  /// abonos o si son intereses, lo impide.
  Future<void> onExpenseDeleted(Expense expense) async {
    final debtId = expense.debtId;
    if (debtId == null) return;
    if (!expense.isOnCredit) throw const DebtLinkedExpenseException();
    final debt = await _debts.get(debtId);
    if (debt == null) return;
    if (debt.payments.isNotEmpty) throw const DebtHasPaymentsException();
    await _debts.delete(debt.id);
  }

  // ─── Cuotas ───────────────────────────────────────────────────────────────

  /// Cuotas por pagar en [monthKey] (y la del mes anterior si quedó sin
  /// cubrir, marcada como vencida). Lo abonado este mes cubre primero la
  /// vencida; nunca se pide más de lo que falta.
  static List<DebtDue> dueInstallments(
    List<Debt> debts,
    String monthKey,
    DateTime today,
  ) {
    final todayDate = DateTime(today.year, today.month, today.day);
    final previous = MonthKey.previous(monthKey);
    final dues = <DebtDue>[];
    for (final debt in debts) {
      final plan = debt.installment;
      if (plan == null || !debt.isOpen || debt.remaining <= 0) continue;
      final prevDate = _dayIn(previous, plan.dayOfMonth);
      final curDate = _dayIn(monthKey, plan.dayOfMonth);
      final origin = DateTime(debt.date.year, debt.date.month, debt.date.day);

      final paidPrev = debt.paidInMonth(previous);
      var paidCur = debt.paidInMonth(monthKey);
      var shortPrev = origin.isAfter(prevDate)
          ? 0.0
          : _positive(plan.amount - paidPrev);
      final cover = shortPrev < paidCur ? shortPrev : paidCur;
      shortPrev -= cover;
      paidCur -= cover;
      var curDue = origin.isAfter(curDate)
          ? 0.0
          : _positive(plan.amount - paidCur);

      var left = debt.remaining;
      shortPrev = Money.round(shortPrev < left ? shortPrev : left);
      left -= shortPrev;
      curDue = Money.round(curDue < left ? curDue : left);

      if (shortPrev > 0.005) {
        dues.add((
          debt: debt,
          monthKey: previous,
          date: prevDate,
          amount: shortPrev,
          isDue: true,
        ));
      }
      if (curDue > 0.005) {
        dues.add((
          debt: debt,
          monthKey: monthKey,
          date: curDate,
          amount: curDue,
          isDue: !curDate.isAfter(todayDate),
        ));
      }
    }
    dues.sort((a, b) => a.date.compareTo(b.date));
    return dues;
  }

  static double _positive(double v) => v > 0 ? v : 0;

  static DateTime _dayIn(String monthKey, int day) {
    final last = MonthKey.lastDay(monthKey);
    return DateTime(last.year, last.month, day.clamp(1, last.day));
  }

  // ─── Apoyo ────────────────────────────────────────────────────────────────

  void _checkAmount(double amount) {
    if (amount.isNaN || amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'debe ser mayor que 0');
    }
  }

  Future<void> _ensureOpen(String key) async {
    final budget = await _budgets.getBudget(key);
    if (budget?.closed ?? false) throw MonthClosedException(key);
  }

  /// Aplica [change] al mes [key] (creándolo si no existe). Falla si el mes
  /// está cerrado.
  Future<void> _editMonth(
    String key,
    MonthlyBudget Function(MonthlyBudget) change,
  ) async {
    var stored = await _budgets.getBudget(key);
    if (stored == null) {
      // Solo se crea el mes actual (o uno futuro); un mes pasado sin datos
      // quedaría fuera de la cadena de saldos arrastrados.
      if (key.compareTo(MonthKey.of(_clock())) < 0) {
        throw MonthNotStartedException(key);
      }
      stored = MonthlyBudget(monthKey: key, totalBudget: 0);
    }
    if (stored.closed) throw MonthClosedException(key);
    await _budgets.saveBudget(change(stored));
  }

  DebtMovement _incoming(Debt debt) => DebtMovement(
    debtId: debt.id,
    amount: debt.amount,
    method: debt.method ?? PaymentMethod.bank,
    date: debt.date,
    label: _label('Préstamo', debt),
  );

  static String _label(String what, Debt debt) {
    final who = debt.contactName?.trim();
    return who == null || who.isEmpty
        ? '$what · ${debt.title}'
        : '$what · $who';
  }

  /// Marca la deuda como pagada cuando ya no falta nada (y la reabre si
  /// vuelve a faltar algo).
  Debt _withStatus(Debt debt) {
    if (debt.status == DebtStatus.forgiven) return debt;
    if (debt.remaining <= 0) {
      return debt.copyWith(
        status: DebtStatus.paid,
        closedAt: debt.closedAt ?? DateTime.now(),
      );
    }
    return debt.copyWith(status: DebtStatus.open, clearClosedAt: true);
  }

  Future<Expense?> _findExpense(String id, DateTime date) async {
    for (final e in await _expenses.getMonth(MonthKey.of(date))) {
      if (e.id == id) return e;
    }
    return null;
  }

  static Expense _unlinked(Expense e, PaymentMethod? method) => Expense(
    id: e.id,
    amount: e.amount,
    categoryId: e.categoryId,
    description: e.description,
    date: e.date,
    paymentMethod: method,
    recurringId: e.recurringId,
  );
}

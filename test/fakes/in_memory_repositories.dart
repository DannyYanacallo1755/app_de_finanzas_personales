import 'dart:async';

import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/contact_repository.dart';
import 'package:contador/data/repositories/debt_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/contact.dart';
import 'package:contador/domain/models/debt.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/recurring_expense.dart';

class InMemoryBudgetRepository implements BudgetRepository {
  final Map<String, MonthlyBudget> budgets = {};
  int saveCount = 0;

  /// Si no es `null`, las escrituras lanzan este error (simula un fallo).
  Object? failWritesWith;

  @override
  Future<MonthlyBudget?> getBudget(String monthKey) async => budgets[monthKey];

  @override
  Future<void> saveBudget(MonthlyBudget budget) async {
    final failure = failWritesWith;
    if (failure != null) throw failure;
    saveCount++;
    budgets[budget.monthKey] = budget;
  }

  @override
  Future<void> saveBudgets(List<MonthlyBudget> list) async {
    final failure = failWritesWith;
    if (failure != null) throw failure;
    saveCount += list.length;
    for (final budget in list) {
      budgets[budget.monthKey] = budget;
    }
  }

  @override
  Future<List<MonthlyBudget>> getAllBudgets() async =>
      budgets.values.toList()..sort((a, b) => a.monthKey.compareTo(b.monthKey));
}

class InMemoryExpenseRepository implements ExpenseRepository {
  final Map<String, Expense> _items = {};
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _nextId = 0;

  /// Si no es `null`, las escrituras lanzan este error (simula un fallo).
  Object? failWritesWith;

  void _checkWrite() {
    final failure = failWritesWith;
    if (failure != null) throw failure;
  }

  List<Expense> get all => _items.values.toList();

  List<Expense> _month(String monthKey) =>
      _items.values.where((e) => MonthKey.of(e.date) == monthKey).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  @override
  Stream<List<Expense>> watchMonth(String monthKey) {
    late final StreamController<List<Expense>> controller;
    StreamSubscription<void>? changes;
    controller = StreamController<List<Expense>>(
      onListen: () {
        controller.add(_month(monthKey));
        changes = _changes.stream.listen(
          (_) => controller.add(_month(monthKey)),
        );
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<List<Expense>> getMonth(String monthKey) async => _month(monthKey);

  @override
  Future<void> add(Expense expense) async {
    _checkWrite();
    final id = expense.id.isEmpty ? 'e${_nextId++}' : expense.id;
    _items[id] = expense.copyWith(id: id);
    _changes.add(null);
  }

  @override
  Future<void> update(Expense expense) async {
    _checkWrite();
    _items[expense.id] = expense;
    _changes.add(null);
  }

  @override
  Future<void> delete(String id) async {
    _checkWrite();
    _items.remove(id);
    _changes.add(null);
  }
}

class InMemoryRecurringExpenseRepository implements RecurringExpenseRepository {
  final Map<String, RecurringExpense> items = {};
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _nextId = 0;

  List<RecurringExpense> get _sorted =>
      items.values.toList()
        ..sort((a, b) => a.dayOfMonth.compareTo(b.dayOfMonth));

  @override
  Stream<List<RecurringExpense>> watchAll() {
    late final StreamController<List<RecurringExpense>> controller;
    StreamSubscription<void>? changes;
    controller = StreamController<List<RecurringExpense>>(
      onListen: () {
        controller.add(_sorted);
        changes = _changes.stream.listen((_) => controller.add(_sorted));
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<List<RecurringExpense>> getAll() async => _sorted;

  @override
  Future<void> save(RecurringExpense item) async {
    final id = item.id.isEmpty ? 'r${_nextId++}' : item.id;
    items[id] = item.copyWith(id: id);
    _changes.add(null);
  }

  @override
  Future<void> delete(String id) async {
    items.remove(id);
    _changes.add(null);
  }
}

class InMemoryDebtRepository implements DebtRepository {
  final Map<String, Debt> items = {};
  final StreamController<void> _changes = StreamController<void>.broadcast();

  List<Debt> get _sorted =>
      items.values.toList()..sort((a, b) => b.date.compareTo(a.date));

  @override
  Stream<List<Debt>> watchAll() {
    late final StreamController<List<Debt>> controller;
    StreamSubscription<void>? changes;
    controller = StreamController<List<Debt>>(
      onListen: () {
        controller.add(_sorted);
        changes = _changes.stream.listen((_) => controller.add(_sorted));
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<List<Debt>> getAll() async => _sorted;

  @override
  Future<Debt?> get(String id) async => items[id];

  @override
  Future<void> save(Debt debt) async {
    items[debt.id] = debt;
    _changes.add(null);
  }

  @override
  Future<void> delete(String id) async {
    items.remove(id);
    _changes.add(null);
  }
}

class InMemoryContactRepository implements ContactRepository {
  final Map<String, Contact> items = {};
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _nextId = 0;

  List<Contact> get _sorted =>
      items.values.toList()..sort((a, b) => a.name.compareTo(b.name));

  @override
  Stream<List<Contact>> watchAll() {
    late final StreamController<List<Contact>> controller;
    StreamSubscription<void>? changes;
    controller = StreamController<List<Contact>>(
      onListen: () {
        controller.add(_sorted);
        changes = _changes.stream.listen((_) => controller.add(_sorted));
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<List<Contact>> getAll() async => _sorted;

  @override
  Future<String> save(Contact contact) async {
    final id = contact.id.isEmpty ? 'c${_nextId++}' : contact.id;
    items[id] = contact.copyWith(id: id);
    _changes.add(null);
    return id;
  }

  @override
  Future<void> delete(String id) async {
    items.remove(id);
    _changes.add(null);
  }
}

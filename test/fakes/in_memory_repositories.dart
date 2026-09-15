import 'dart:async';

import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/recurring_expense.dart';

class InMemoryBudgetRepository implements BudgetRepository {
  final Map<String, MonthlyBudget> budgets = {};
  int saveCount = 0;

  @override
  Future<MonthlyBudget?> getBudget(String monthKey) async => budgets[monthKey];

  @override
  Future<void> saveBudget(MonthlyBudget budget) async {
    saveCount++;
    budgets[budget.monthKey] = budget;
  }

  @override
  Future<List<MonthlyBudget>> getAllBudgets() async => budgets.values.toList()
    ..sort((a, b) => a.monthKey.compareTo(b.monthKey));
}

class InMemoryExpenseRepository implements ExpenseRepository {
  final Map<String, Expense> _items = {};
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _nextId = 0;

  List<Expense> get all => _items.values.toList();

  List<Expense> _month(String monthKey) => _items.values
      .where((e) => MonthKey.of(e.date) == monthKey)
      .toList()
    ..sort((a, b) => b.date.compareTo(a.date));

  @override
  Stream<List<Expense>> watchMonth(String monthKey) {
    late final StreamController<List<Expense>> controller;
    StreamSubscription<void>? changes;
    controller = StreamController<List<Expense>>(
      onListen: () {
        controller.add(_month(monthKey));
        changes = _changes.stream.listen((_) => controller.add(_month(monthKey)));
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<List<Expense>> getMonth(String monthKey) async => _month(monthKey);

  @override
  Future<void> add(Expense expense) async {
    final id = expense.id.isEmpty ? 'e${_nextId++}' : expense.id;
    _items[id] = expense.copyWith(id: id);
    _changes.add(null);
  }

  @override
  Future<void> update(Expense expense) async {
    _items[expense.id] = expense;
    _changes.add(null);
  }

  @override
  Future<void> delete(String id) async {
    _items.remove(id);
    _changes.add(null);
  }
}

class InMemoryRecurringExpenseRepository implements RecurringExpenseRepository {
  final Map<String, RecurringExpense> items = {};
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _nextId = 0;

  List<RecurringExpense> get _sorted => items.values.toList()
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

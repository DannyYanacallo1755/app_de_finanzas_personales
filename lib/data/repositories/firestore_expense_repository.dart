import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/services/firestore_service.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_key.dart';

class FirestoreExpenseRepository implements ExpenseRepository {
  FirestoreExpenseRepository(this._service);

  final FirestoreService _service;

  Query<Map<String, dynamic>> _monthQuery(String monthKey) => _service.expenses
      .where('date',
          isGreaterThanOrEqualTo:
              Timestamp.fromDate(MonthKey.firstDay(monthKey)))
      .where('date',
          isLessThan: Timestamp.fromDate(MonthKey.endExclusive(monthKey)))
      .orderBy('date', descending: true);

  @override
  Stream<List<Expense>> watchMonth(String monthKey) => _monthQuery(monthKey)
      .snapshots()
      .map((snap) => snap.docs.map(Expense.fromDoc).toList());

  @override
  Future<List<Expense>> getMonth(String monthKey) async {
    final snap = await _monthQuery(monthKey).get();
    return snap.docs.map(Expense.fromDoc).toList();
  }

  @override
  Future<void> add(Expense expense) {
    // Sin id, se genera localmente para no depender del servidor.
    final doc = expense.id.isEmpty
        ? _service.expenses.doc()
        : _service.expenses.doc(expense.id);
    return dispatchWrite(doc.set(expense.toMap()));
  }

  @override
  Future<void> update(Expense expense) =>
      dispatchWrite(_service.expenses.doc(expense.id).update(expense.toMap()));

  @override
  Future<void> delete(String id) =>
      dispatchWrite(_service.expenses.doc(id).delete());
}

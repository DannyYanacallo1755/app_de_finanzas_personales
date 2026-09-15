import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/data/services/firestore_service.dart';
import 'package:contador/domain/models/recurring_expense.dart';

class FirestoreRecurringExpenseRepository
    implements RecurringExpenseRepository {
  FirestoreRecurringExpenseRepository(this._service);

  final FirestoreService _service;

  @override
  Stream<List<RecurringExpense>> watchAll() => _service.recurring
      .orderBy('dayOfMonth')
      .snapshots()
      .map((snap) => snap.docs
          .map((doc) => RecurringExpense.fromMap(doc.id, doc.data()))
          .toList());

  @override
  Future<List<RecurringExpense>> getAll() async {
    final snap = await _service.recurring.orderBy('dayOfMonth').get();
    return snap.docs
        .map((doc) => RecurringExpense.fromMap(doc.id, doc.data()))
        .toList();
  }

  @override
  Future<void> save(RecurringExpense item) {
    // Sin id, se genera localmente para no depender del servidor.
    final doc = item.id.isEmpty
        ? _service.recurring.doc()
        : _service.recurring.doc(item.id);
    return dispatchWrite(doc.set(item.toMap()));
  }

  @override
  Future<void> delete(String id) =>
      dispatchWrite(_service.recurring.doc(id).delete());
}

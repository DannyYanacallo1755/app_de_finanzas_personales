import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:contador/data/repositories/debt_repository.dart';
import 'package:contador/data/services/firestore_service.dart';
import 'package:contador/domain/models/debt.dart';

class FirestoreDebtRepository implements DebtRepository {
  FirestoreDebtRepository(this._service);

  final FirestoreService _service;

  List<Debt> _map(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) => [
    for (final doc in docs) Debt.fromMap(doc.id, doc.data()),
  ];

  @override
  Stream<List<Debt>> watchAll() => _service.debts
      .orderBy('date', descending: true)
      .snapshots()
      .map((snap) => _map(snap.docs));

  @override
  Future<List<Debt>> getAll() async {
    final snap = await _service.debts.orderBy('date', descending: true).get();
    return _map(snap.docs);
  }

  @override
  Future<Debt?> get(String id) async {
    final doc = await _service.debts.doc(id).get();
    final data = doc.data();
    return data == null ? null : Debt.fromMap(doc.id, data);
  }

  @override
  Future<void> save(Debt debt) =>
      dispatchWrite(_service.debts.doc(debt.id).set(debt.toMap()));

  @override
  Future<void> delete(String id) =>
      dispatchWrite(_service.debts.doc(id).delete());
}

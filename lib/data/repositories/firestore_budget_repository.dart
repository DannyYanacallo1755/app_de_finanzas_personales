import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/services/firestore_service.dart';
import 'package:contador/domain/models/monthly_budget.dart';

class FirestoreBudgetRepository implements BudgetRepository {
  FirestoreBudgetRepository(this._service);

  final FirestoreService _service;

  @override
  Future<MonthlyBudget?> getBudget(String monthKey) async {
    final doc = await _service.budgets.doc(monthKey).get();
    final data = doc.data();
    if (!doc.exists || data == null) return null;
    return MonthlyBudget.fromMap(monthKey, data);
  }

  @override
  Future<void> saveBudget(MonthlyBudget budget) => dispatchWrite(
      _service.budgets.doc(budget.monthKey).set(budget.toMap()));

  @override
  Future<void> saveBudgets(List<MonthlyBudget> budgets) {
    final batch = _service.batch();
    for (final budget in budgets) {
      batch.set(_service.budgets.doc(budget.monthKey), budget.toMap());
    }
    return dispatchWrite(batch.commit());
  }

  @override
  Future<List<MonthlyBudget>> getAllBudgets() async {
    final snap = await _service.budgets.get();
    return snap.docs
        .map((doc) => MonthlyBudget.fromMap(doc.id, doc.data()))
        .toList()
      ..sort((a, b) => a.monthKey.compareTo(b.monthKey));
  }
}

import 'dart:async';

import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:flutter/foundation.dart';

/// Estado de la pantalla de gastos esperados.
class RecurringExpensesViewModel extends ChangeNotifier {
  RecurringExpensesViewModel({
    required RecurringExpenseRepository repository,
    required Future<void> Function() onChanged,
    DateTime Function()? clock,
  }) : _repository = repository,
       _onChanged = onChanged,
       _clock = clock ?? DateTime.now;

  final RecurringExpenseRepository _repository;

  /// Se llama tras cada cambio para que la app registre o recalcule los fijos.
  final Future<void> Function() _onChanged;
  final DateTime Function() _clock;

  List<RecurringExpense> _items = const [];
  bool _loading = true;
  StreamSubscription<List<RecurringExpense>>? _sub;
  bool _disposed = false;

  List<RecurringExpense> get items => _items;
  bool get loading => _loading;

  /// Mes actual (`yyyy-MM`) según el reloj del view model.
  String get currentMonth => MonthKey.of(_clock());

  /// Suma de los gastos activos que se repiten cada mes (sin los únicos).
  double get monthlyTotal => _items
      .where((item) => item.active && !item.isOneTime)
      .fold(0.0, (sum, item) => sum + item.amount);

  void load() {
    _sub = _repository.watchAll().listen((list) {
      _items = list;
      _loading = false;
      _notify();
    });
  }

  /// Un gasto único empieza en el mes de su fecha. Uno mensual empieza este
  /// mes siempre: confirmar es manual, así que no puede duplicar un pago.
  Future<void> create(RecurringDraft draft) => _save(
    RecurringExpense.fromDraft(draft, startMonth: _startMonthFor(draft)),
  );

  String _startMonthFor(RecurringDraft draft) =>
      MonthKey.of(draft.onDate ?? _clock());

  /// Si cambia el tipo de repetición o el mes de un gasto único, el gasto
  /// empieza de nuevo como si se creara hoy: lo registrado antes (de otro
  /// tipo u otro mes) no debe ocultarlo.
  Future<void> edit(RecurringExpense item, RecurringDraft draft) {
    final newDate = draft.onDate;
    final oldDate = item.onDate;
    final restarts =
        (newDate == null) != (oldDate == null) ||
        (newDate != null &&
            oldDate != null &&
            MonthKey.of(newDate) != MonthKey.of(oldDate));
    return _save(
      RecurringExpense.fromDraft(
        draft,
        id: item.id,
        active: item.active,
        startMonth: restarts ? _startMonthFor(draft) : item.startMonth,
        lastGeneratedMonth: restarts ? null : item.lastGeneratedMonth,
      ),
    );
  }

  /// Vuelve a dejar [item] pendiente este mes (se cerró por error). Los
  /// pagos ya anotados se conservan.
  Future<void> reopen(RecurringExpense item) =>
      _save(item.copyWith(lastGeneratedMonth: MonthKey.previous(currentMonth)));

  Future<void> toggleActive(RecurringExpense item) =>
      _save(item.copyWith(active: !item.active));

  Future<void> delete(RecurringExpense item) async {
    await _repository.delete(item.id);
    await _onChanged();
  }

  Future<void> _save(RecurringExpense item) async {
    await _repository.save(item);
    await _onChanged();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}

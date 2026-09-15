import 'package:contador/domain/models/month_comparison.dart';
import 'package:contador/domain/use_cases/month_comparison_service.dart';
import 'package:flutter/foundation.dart';

/// Estado de la pantalla de comparación entre meses.
class MonthComparisonViewModel extends ChangeNotifier {
  MonthComparisonViewModel({
    required MonthComparisonService service,
    required this.untilMonthKey,
  }) : _service = service;

  final MonthComparisonService _service;
  final String untilMonthKey;

  MonthComparison? _comparison;
  bool _loading = true;
  String? _error;
  bool _disposed = false;

  MonthComparison? get comparison => _comparison;
  bool get loading => _loading;
  String? get error => _error;

  Future<void> load() async {
    try {
      _comparison = await _service.lastMonths(untilMonthKey);
    } catch (_) {
      _error = 'No se pudo cargar la comparativa. Revisa tu conexión.';
    } finally {
      _loading = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

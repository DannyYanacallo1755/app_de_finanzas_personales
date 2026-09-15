import 'package:contador/ui/features/expenses/views/add_expense_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AddExpenseScreen.defaultDateFor', () {
    test('uses now when viewing the current month', () {
      final now = DateTime(2026, 9, 15, 18, 30);

      expect(AddExpenseScreen.defaultDateFor(DateTime(2026, 9), now), now);
    });

    test('uses the last day of a past month at noon', () {
      expect(
        AddExpenseScreen.defaultDateFor(
            DateTime(2026, 2), DateTime(2026, 9, 15)),
        DateTime(2026, 2, 28, 12),
      );
    });
  });
}

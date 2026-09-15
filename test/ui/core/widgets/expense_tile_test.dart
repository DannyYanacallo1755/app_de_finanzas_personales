import 'package:contador/domain/models/expense.dart';
import 'package:contador/ui/core/widgets/expense_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  testWidgets('labels expenses registered from an expected expense',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ExpenseTile(
          expense: Expense(
            id: 'rec_r1_2026-09',
            amount: 25,
            categoryId: 'services',
            description: 'Luz',
            date: DateTime(2026, 9, 1, 9),
            recurringId: 'r1',
          ),
        ),
      ),
    ));

    expect(find.textContaining('Esperado'), findsOneWidget);
    expect(find.textContaining('Fijo'), findsNothing);
  });
}

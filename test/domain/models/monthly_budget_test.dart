import 'package:contador/domain/models/additional_income.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MonthlyBudget', () {
    test('toMap/fromMap keeps carry over and closing state', () {
      final original = MonthlyBudget(
        monthKey: '2026-08',
        income: 1000,
        totalBudget: 800,
        carryOver: -50,
        carryOverFrom: '2026-07',
        closed: true,
        closedAt: DateTime(2026, 9, 1, 10),
        closingBalance: 120.5,
        closeDismissed: true,
      );

      final restored = MonthlyBudget.fromMap('2026-08', original.toMap());

      expect(restored.closeDismissed, isTrue);

      expect(restored.carryOver, -50);
      expect(restored.carryOverFrom, '2026-07');
      expect(restored.closed, isTrue);
      expect(restored.closedAt, DateTime(2026, 9, 1, 10));
      expect(restored.closingBalance, 120.5);
    });

    test('fromMap reads documents saved before carry over existed', () {
      final legacy = MonthlyBudget.fromMap('2026-06', {
        'income': 900,
        'totalBudget': 700,
      });

      expect(legacy.carryOver, 0);
      expect(legacy.carryOverFrom, isNull);
      expect(legacy.closed, isFalse);
      expect(legacy.closeDismissed, isFalse);
      expect(legacy.closingBalance, isNull);
    });

    test('available adds carry over to all incomes', () {
      final budget = MonthlyBudget(
        monthKey: '2026-09',
        income: 1000,
        additionalIncomes: [AdditionalIncome(label: 'Bono', amount: 200)],
        totalBudget: 0,
        carryOver: 450,
      );

      expect(budget.available, 1650);
    });

    test(
      'asTemplateFor copies config but not extras, carry over or closing',
      () {
        final august = MonthlyBudget(
          monthKey: '2026-08',
          income: 1000,
          additionalIncomes: [AdditionalIncome(label: 'Bono', amount: 200)],
          totalBudget: 800,
          useCategoryBudgets: true,
          categoryBudgets: {'food': 300},
          carryOver: 100,
          carryOverFrom: '2026-07',
          closed: true,
          closingBalance: 450,
        );

        final september = august.asTemplateFor('2026-09');

        expect(september.monthKey, '2026-09');
        expect(september.income, 1000);
        expect(september.totalBudget, 800);
        expect(september.categoryBudgets, {'food': 300});
        expect(september.additionalIncomes, isEmpty);
        expect(september.carryOver, 0);
        expect(september.carryOverFrom, isNull);
        expect(september.closed, isFalse);
        expect(september.closingBalance, isNull);
      },
    );

    test('withConfigFrom takes edited config and keeps month state', () {
      final stored = MonthlyBudget(
        monthKey: '2026-09',
        income: 1000,
        totalBudget: 800,
        carryOver: 450,
        carryOverFrom: '2026-08',
        closeDismissed: true,
      );
      final edited = MonthlyBudget(
        monthKey: '2026-09',
        income: 2000,
        additionalIncomes: [AdditionalIncome(label: 'Freelance', amount: 300)],
        totalBudget: 900,
      );

      final merged = stored.withConfigFrom(edited);

      expect(merged.income, 2000);
      expect(merged.totalBudget, 900);
      expect(merged.additionalIncomes.single.label, 'Freelance');
      expect(merged.carryOver, 450);
      expect(merged.carryOverFrom, '2026-08');
      expect(merged.closeDismissed, isTrue);
    });
  });
}

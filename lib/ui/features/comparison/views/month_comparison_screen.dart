import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/category.dart';
import 'package:contador/domain/models/month_comparison.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/month_summary.dart';
import 'package:contador/domain/use_cases/month_comparison_service.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/features/comparison/view_models/month_comparison_view_model.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// Evolución de ingresos, gastos y saldo en los últimos meses.
class MonthComparisonScreen extends StatelessWidget {
  const MonthComparisonScreen({super.key, required this.untilMonthKey});

  final String untilMonthKey;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => MonthComparisonViewModel(
        service: MonthComparisonService(
          budgets: context.read<BudgetRepository>(),
          expenses: context.read<ExpenseRepository>(),
        ),
        untilMonthKey: untilMonthKey,
      )..load(),
      child: const _MonthComparisonView(),
    );
  }
}

class _MonthComparisonView extends StatelessWidget {
  const _MonthComparisonView();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MonthComparisonViewModel>();
    final comparison = vm.comparison;
    final previous = comparison?.previous;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('Comparar meses',
            style: TextStyle(
                color: AppTheme.textPrimary, fontWeight: FontWeight.bold)),
      ),
      body: vm.loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primary))
          : comparison == null
              ? Center(
                  child: Text(vm.error ?? 'Sin datos',
                      style: const TextStyle(color: AppTheme.textSecondary)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    const _SectionLabel('INGRESOS Y GASTOS'),
                    const SizedBox(height: 12),
                    _BarsChart(comparison: comparison),
                    const SizedBox(height: 10),
                    const _Legend(),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            label: 'Promedio gastado',
                            value: AppTheme.formatCurrency(
                                comparison.averageSpent),
                            color: AppTheme.danger,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatCard(
                            label: 'Saldo actual',
                            value: AppTheme.formatCurrency(
                                comparison.current.balance),
                            color: comparison.current.balance < 0
                                ? AppTheme.danger
                                : AppTheme.income,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const _SectionLabel('MES A MES'),
                    const SizedBox(height: 8),
                    for (final month in comparison.months.reversed)
                      _MonthRow(summary: month),
                    if (previous != null &&
                        comparison.categoryChanges.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      _SectionLabel(
                          'CATEGORÍAS VS ${AppTheme.formatMonth(MonthKey.firstDay(previous.monthKey)).toUpperCase()}'),
                      const SizedBox(height: 8),
                      for (final change in comparison.categoryChanges)
                        _CategoryChangeRow(change: change),
                    ],
                  ],
                ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppTheme.textSecondary,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.4,
      ),
    );
  }
}

class _BarsChart extends StatelessWidget {
  const _BarsChart({required this.comparison});

  final MonthComparison comparison;

  static const _maxBarHeight = 140.0;

  @override
  Widget build(BuildContext context) {
    final max = comparison.maxAmount;
    double heightFor(double value) =>
        max <= 0 ? 0 : value / max * _maxBarHeight;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final month in comparison.months)
            Expanded(
              child: Column(
                children: [
                  SizedBox(
                    height: _maxBarHeight,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _Bar(
                            height: heightFor(month.totalIncome),
                            color: AppTheme.income),
                        const SizedBox(width: 3),
                        _Bar(
                            height: heightFor(month.totalSpent),
                            color: AppTheme.danger),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    DateFormat('MMM', 'es_ES')
                        .format(MonthKey.firstDay(month.monthKey)),
                    style: TextStyle(
                      color: identical(month, comparison.current)
                          ? AppTheme.textPrimary
                          : AppTheme.textSecondary,
                      fontSize: 11,
                      fontWeight: identical(month, comparison.current)
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.height, required this.color});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      width: 10,
      height: height,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(Color color, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                  color: color, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(width: 6),
            Text(label,
                style: const TextStyle(
                    color: AppTheme.textSecondary, fontSize: 12)),
          ],
        );

    return Wrap(
      spacing: 16,
      children: [
        item(AppTheme.income, 'Ingresos'),
        item(AppTheme.danger, 'Gastado'),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style:
                  const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(
                  color: color, fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _MonthRow extends StatelessWidget {
  const _MonthRow({required this.summary});

  final MonthSummary summary;

  @override
  Widget build(BuildContext context) {
    final balance = summary.balance;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppTheme.formatMonth(MonthKey.firstDay(summary.monthKey)),
                    style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  'Ingresos ${AppTheme.formatCurrency(summary.totalIncome)} · '
                  'Gastado ${AppTheme.formatCurrency(summary.totalSpent)}',
                  style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 11),
                ),
              ],
            ),
          ),
          Text(
            AppTheme.formatCurrency(balance),
            style: TextStyle(
              color: balance < 0 ? AppTheme.danger : AppTheme.income,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChangeRow extends StatelessWidget {
  const _CategoryChangeRow({required this.change});

  final CategoryChange change;

  @override
  Widget build(BuildContext context) {
    final category = Category.findById(change.categoryId);
    final percent = change.percent;
    final up = change.difference > 0;
    final color = up ? AppTheme.danger : AppTheme.success;
    final badge = percent == null
        ? 'nuevo'
        : '${up ? '+' : ''}${percent.toStringAsFixed(0)}%';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(category.icon, color: category.color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(category.name,
                    style: const TextStyle(
                        color: AppTheme.textPrimary, fontSize: 13)),
                Text(
                  '${AppTheme.formatCurrency(change.previous)} → '
                  '${AppTheme.formatCurrency(change.current)}',
                  style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 11),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(badge,
                style: TextStyle(
                    color: color, fontSize: 11, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/category.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/month_summary.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/features/expenses/views/add_expense_screen.dart';
import 'package:contador/ui/features/month_close/view_models/month_close_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

/// Resumen de cierre de un mes: resultado, desglose, correcciones de última
/// hora y traspaso del saldo al mes siguiente.
class MonthCloseSheet extends StatelessWidget {
  const MonthCloseSheet({super.key});

  /// Devuelve `true` si el mes quedó cerrado (o ya lo estaba).
  static Future<bool?> show(BuildContext context, String monthKey) {
    final app = context.read<AppProvider>();
    final budgets = context.read<BudgetRepository>();
    final expenses = context.read<ExpenseRepository>();
    final recurring = context.read<RecurringExpenseRepository>();
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => ChangeNotifierProvider(
        create: (_) => MonthCloseViewModel(
          monthKey: monthKey,
          budgets: budgets,
          expenses: expenses,
          recurring: recurring,
          app: app,
        )..load(),
        child: const MonthCloseSheet(),
      ),
    );
  }

  static bool _monthFinished(String monthKey) =>
      !MonthKey.endExclusive(monthKey).isAfter(DateTime.now());

  Future<void> _addExpense(BuildContext context, String monthKey) {
    final last = MonthKey.lastDay(monthKey);
    final now = DateTime.now();
    final date = last.isAfter(now)
        ? now
        : DateTime(last.year, last.month, last.day, 12);
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddExpenseScreen(initialDate: date),
      ),
    );
  }

  Future<void> _addIncome(BuildContext context, MonthCloseViewModel vm) async {
    final result = await showDialog<(String, double)>(
      context: context,
      builder: (_) => const _AddIncomeDialog(),
    );
    if (result == null) return;
    await vm.addIncome(result.$1, result.$2);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MonthCloseViewModel>();
    final monthName = AppTheme.formatMonth(MonthKey.firstDay(vm.monthKey));
    final nextName = AppTheme.formatMonth(MonthKey.firstDay(vm.nextMonthKey));
    final summary = vm.summary;

    return PopScope(
      canPop: !vm.closing,
      child: FractionallySizedBox(
        heightFactor: 0.92,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: vm.loading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppTheme.primary),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                      children: [
                        _SectionLabel('RESUMEN DE ${monthName.toUpperCase()}'),
                        const SizedBox(height: 12),
                        _ResultHeadline(balance: summary.balance),
                        if (!vm.alreadyClosed &&
                            !_monthFinished(vm.monthKey)) ...[
                          const SizedBox(height: 16),
                          const _Notice(
                            'El mes aún no termina. Los gastos que registres '
                            'después también se descontarán del saldo que pasa.',
                          ),
                        ],
                        const SizedBox(height: 24),
                        _Breakdown(summary: summary),
                        if (summary.topCategories.isNotEmpty) ...[
                          const SizedBox(height: 24),
                          const _SectionLabel('EN QUÉ SE FUE'),
                          const SizedBox(height: 12),
                          for (final entry in summary.topCategories.take(3))
                            _CategoryShare(
                              category: Category.findById(entry.key),
                              amount: entry.value,
                              total: summary.totalSpent,
                            ),
                        ],
                        const SizedBox(height: 24),
                        const _SectionLabel('¿OLVIDASTE ALGO?'),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _ActionButton(
                                icon: Icons.remove_circle_outline_rounded,
                                label: 'Gasto',
                                color: AppTheme.danger,
                                onTap: () => _addExpense(context, vm.monthKey),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _ActionButton(
                                icon: Icons.add_circle_outline_rounded,
                                label: 'Ingreso extra',
                                color: AppTheme.income,
                                onTap: () => _addIncome(context, vm),
                              ),
                            ),
                          ],
                        ),
                        if (vm.upcomingRecurring.isNotEmpty) ...[
                          const SizedBox(height: 24),
                          _SectionLabel(
                            'GASTOS ESPERADOS DE ${nextName.toUpperCase()}',
                          ),
                          const SizedBox(height: 8),
                          for (final item in vm.upcomingRecurring)
                            _AmountRow(
                              '${item.description.isEmpty ? Category.findById(item.categoryId).name : item.description} · ${item.onDate != null ? AppTheme.formatDate(item.onDate!) : 'día ${item.dayOfMonth}'}',
                              -item.amount,
                              signed: true,
                            ),
                        ],
                        if (vm.asksForConfig) ...[
                          const SizedBox(height: 24),
                          _SectionLabel(
                            'CONFIGURACIÓN DE ${nextName.toUpperCase()}',
                          ),
                          const SizedBox(height: 12),
                          _ChoiceTile(
                            selected: vm.copyConfig,
                            title: 'Usar la misma configuración',
                            subtitle:
                                'Ingresos, presupuesto, categorías y quincenas',
                            onTap: () => vm.setCopyConfig(true),
                          ),
                          _ChoiceTile(
                            selected: !vm.copyConfig,
                            title: 'Configurar desde cero',
                            subtitle: 'Empiezas solo con el saldo que pasa',
                            onTap: () => vm.setCopyConfig(false),
                          ),
                        ],
                      ],
                    ),
            ),
            _BottomBar(vm: vm, nextName: nextName),
          ],
        ),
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

class _ResultHeadline extends StatelessWidget {
  const _ResultHeadline({required this.balance});

  final double balance;

  @override
  Widget build(BuildContext context) {
    final negative = balance < 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          negative ? 'Te faltaron' : 'Te sobraron',
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 15),
        ),
        const SizedBox(height: 2),
        Text(
          AppTheme.formatCurrency(balance.abs()),
          style: TextStyle(
            color: negative ? AppTheme.danger : AppTheme.income,
            fontSize: 44,
            fontWeight: FontWeight.bold,
            letterSpacing: -2,
          ),
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.warning.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: AppTheme.warning,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: AppTheme.warning, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.summary});

  final MonthSummary summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (s.carryOver != 0)
            _AmountRow('Saldo del mes anterior', s.carryOver, signed: true),
          _AmountRow('Ingreso base', s.baseIncome),
          if (s.additionalIncome > 0)
            _AmountRow('Ingresos extra', s.additionalIncome),
          _AmountRow(
            'Gastado (${s.expenseCount})',
            -s.totalSpent,
            signed: true,
          ),
          const Divider(height: 20),
          _AmountRow('Saldo final', s.balance, signed: true, bold: true),
          if (s.totalBudget > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Usaste el ${(s.totalSpent / s.totalBudget * 100).toStringAsFixed(0)}% '
              'de tu presupuesto de ${AppTheme.formatCurrency(s.totalBudget)}',
              style: TextStyle(
                color: s.isOverBudget
                    ? AppTheme.danger
                    : AppTheme.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow(
    this.label,
    this.amount, {
    this.signed = false,
    this.bold = false,
  });

  final String label;
  final double amount;
  final bool signed;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final color = !signed
        ? AppTheme.textPrimary
        : amount < 0
        ? AppTheme.danger
        : AppTheme.income;
    final sign = signed ? (amount < 0 ? '-' : '+') : '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: bold ? AppTheme.textPrimary : AppTheme.textSecondary,
                fontSize: 13,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Text(
            '$sign${AppTheme.formatCurrency(amount.abs())}',
            style: TextStyle(
              color: color,
              fontSize: bold ? 16 : 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryShare extends StatelessWidget {
  const _CategoryShare({
    required this.category,
    required this.amount,
    required this.total,
  });

  final Category category;
  final double amount;
  final double total;

  @override
  Widget build(BuildContext context) {
    final ratio = total > 0 ? amount / total : 0.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(category.icon, color: category.color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        category.name,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Text(
                      AppTheme.formatCurrency(amount),
                      style: TextStyle(
                        color: category.color,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 4,
                    backgroundColor: category.color.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation(category.color),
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

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.primary.withValues(alpha: 0.12)
              : AppTheme.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppTheme.primary : AppTheme.border,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? AppTheme.primary : AppTheme.textSecondary,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.vm, required this.nextName});

  final MonthCloseViewModel vm;
  final String nextName;

  Future<void> _dismiss(BuildContext context) async {
    final monthName = AppTheme.formatMonth(MonthKey.firstDay(vm.monthKey));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        title: Text(
          '¿No cerrar $monthName?',
          style: const TextStyle(color: AppTheme.textPrimary),
        ),
        content: Text(
          'El saldo de $monthName no pasará a $nextName y no volveremos a '
          'proponerte cerrarlo. Podrás cerrarlo cuando quieras desde el '
          'menú o desde el aviso del mes.',
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          TextButton(
            key: const Key('month-close-dismiss-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'No cerrar',
              style: TextStyle(color: AppTheme.warning),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final navigator = Navigator.of(context);
    if (await vm.dismiss() && context.mounted) navigator.pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final balance = vm.summary.balance;
    final amount = AppTheme.formatCurrency(balance.abs());
    final label = vm.alreadyClosed
        ? 'Listo'
        : balance < 0
        ? 'Cerrar mes y arrastrar -$amount a $nextName'
        : 'Cerrar mes y pasar $amount a $nextName';

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppTheme.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (vm.error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                vm.error!,
                style: const TextStyle(color: AppTheme.danger, fontSize: 12),
              ),
            ),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              key: const Key('month-close-confirm'),
              onPressed: vm.loading || vm.closing
                  ? null
                  : () async {
                      final navigator = Navigator.of(context);
                      if (await vm.confirmClose() && context.mounted) {
                        HapticFeedback.mediumImpact();
                        navigator.pop(true);
                      }
                    },
              child: vm.closing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : Text(label, textAlign: TextAlign.center),
            ),
          ),
          if (!vm.alreadyClosed)
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: vm.closing
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: const Text(
                      'Más tarde',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                ),
                Expanded(
                  child: TextButton(
                    key: const Key('month-close-dismiss'),
                    onPressed: vm.closing ? null : () => _dismiss(context),
                    child: const Text(
                      'No cerrar este mes',
                      style: TextStyle(color: AppTheme.warning),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _AddIncomeDialog extends StatefulWidget {
  const _AddIncomeDialog();

  @override
  State<_AddIncomeDialog> createState() => _AddIncomeDialogState();
}

class _AddIncomeDialogState extends State<_AddIncomeDialog> {
  final _label = TextEditingController();
  final _amount = TextEditingController();

  @override
  void dispose() {
    _label.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _submit() {
    final label = _label.text.trim();
    final amount = double.tryParse(_amount.text.replaceAll(',', '.'));
    if (label.isEmpty || amount == null || amount <= 0) return;
    Navigator.of(context).pop((label, amount));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.cardBg,
      title: const Text(
        'Ingreso extra',
        style: TextStyle(color: AppTheme.textPrimary),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _label,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Concepto (ej: Reembolso)',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              prefixText: r'$ ',
              hintText: '0.00',
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Cancelar',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        ),
        TextButton(onPressed: _submit, child: const Text('Agregar')),
      ],
    );
  }
}

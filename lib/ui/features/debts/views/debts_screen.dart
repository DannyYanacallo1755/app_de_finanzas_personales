import 'package:contador/domain/models/debt.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/core/motion/animated_amount.dart';
import 'package:contador/ui/core/motion/animated_progress_bar.dart';
import 'package:contador/ui/core/motion/fade_slide_in.dart';
import 'package:contador/ui/core/motion/motion.dart';
import 'package:contador/ui/core/motion/pressable.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/core/widgets/app_sheet.dart';
import 'package:contador/ui/core/widgets/section_label.dart';
import 'package:contador/ui/features/debts/views/contacts_screen.dart';
import 'package:contador/ui/features/debts/views/debt_detail_sheet.dart';
import 'package:contador/ui/features/debts/views/debt_style.dart';
import 'package:contador/ui/features/debts/views/loan_sheet.dart';
import 'package:contador/ui/features/expenses/views/add_expense_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Todo lo que debes: total, deudas abiertas (las vencidas primero) y, plegadas,
/// las ya pagadas o perdonadas.
class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key});

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  bool _showClosed = false;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final today = provider.today;
    final open = [...provider.openDebts]
      ..sort((a, b) {
        final ao = a.isOverdue(today) ? 0 : 1;
        final bo = b.isOverdue(today) ? 0 : 1;
        if (ao != bo) return ao - bo;
        final ad = a.dueDate ?? DateTime(9999);
        final bd = b.dueDate ?? DateTime(9999);
        return ad.compareTo(bd);
      });
    final closed = provider.closedDebts;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Deudas'),
        actions: [
          IconButton(
            key: const Key('debts-contacts'),
            tooltip: 'Contactos',
            icon: const Icon(Icons.people_alt_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ContactsScreen()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('debts-new'),
        onPressed: () => NewDebtSheet.show(context),
        backgroundColor: AppTheme.danger,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nueva deuda'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        children: [
          FadeSlideIn(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DEBES EN TOTAL',
                  style: TextStyle(
                    color: AppTheme.textSecondary.withValues(alpha: 0.8),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 6),
                AnimatedAmount(
                  value: provider.totalOwed,
                  format: AppTheme.formatCurrency,
                  style: TextStyle(
                    color: provider.totalOwed > 0
                        ? AppTheme.danger
                        : AppTheme.success,
                    fontSize: 40,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  open.isEmpty
                      ? 'No tienes deudas abiertas.'
                      : '${open.length} ${open.length == 1 ? 'deuda abierta' : 'deudas abiertas'}',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          if (open.isEmpty) const FadeSlideIn(index: 1, child: _EmptyDebts()),
          for (var i = 0; i < open.length; i++)
            FadeSlideIn(
              key: ValueKey('open-${open[i].id}'),
              index: i + 1,
              child: DebtTile(debt: open[i]),
            ),
          if (closed.isNotEmpty) ...[
            const SizedBox(height: 12),
            Pressable(
              haptic: false,
              onTap: () => setState(() => _showClosed = !_showClosed),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(
                  children: [
                    Expanded(
                      child: SectionLabel(
                        'PAGADAS O PERDONADAS · ${closed.length}',
                      ),
                    ),
                    AnimatedRotation(
                      turns: _showClosed ? 0.5 : 0,
                      duration: Motion.medium,
                      child: const Icon(
                        Icons.expand_more_rounded,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: Motion.medium,
              curve: Motion.enter,
              alignment: Alignment.topCenter,
              child: _showClosed
                  ? Column(
                      children: [for (final d in closed) DebtTile(debt: d)],
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyDebts extends StatelessWidget {
  const _EmptyDebts();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Column(
        children: [
          Icon(Icons.celebration_rounded, color: AppTheme.success, size: 32),
          SizedBox(height: 10),
          Text(
            'Estás al día',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Registra un préstamo o algo que alguien pagó por ti con '
            '"Nueva deuda".',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Una deuda en una lista: a quién, cuánto falta, progreso y fecha.
class DebtTile extends StatelessWidget {
  const DebtTile({super.key, required this.debt});

  final Debt debt;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<AppProvider>();
    final overdue = debt.isOverdue(provider.today);
    final color = !debt.isOpen
        ? AppTheme.success
        : overdue
        ? AppTheme.danger
        : AppTheme.textPrimary;
    final subtitle = [
      debt.contactName ?? debt.kind.label,
      if (!debt.isOpen)
        debt.status == DebtStatus.paid ? 'Pagada' : 'Perdonada'
      else if (debt.dueDate != null)
        overdue
            ? 'Vencida ${debtDate(debt.dueDate!)}'
            : 'Hasta ${debtDate(debt.dueDate!)}'
      else if (debt.installment != null)
        'Cuota ${AppTheme.formatCurrency(debt.installment!.amount)}',
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Pressable(
        key: Key('debt-tile-${debt.id}'),
        scaleTo: 0.98,
        onTap: () => DebtDetailSheet.show(context, debt.id),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          decoration: BoxDecoration(
            color: AppTheme.cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: overdue
                  ? AppTheme.danger.withValues(alpha: 0.4)
                  : AppTheme.border,
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: AppTheme.danger.withValues(alpha: 0.12),
                    child: Icon(
                      debt.kind.icon,
                      color: AppTheme.danger,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          debt.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: overdue
                                ? AppTheme.danger
                                : AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        AppTheme.formatCurrency(
                          debt.isOpen ? debt.remaining : debt.amount,
                        ),
                        style: TextStyle(
                          color: color,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (debt.isOpen && debt.paid > 0)
                        Text(
                          'de ${AppTheme.formatCurrency(debt.amount)}',
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              if (debt.isOpen && debt.paid > 0) ...[
                const SizedBox(height: 10),
                AnimatedProgressBar(
                  value: debt.progress,
                  color: AppTheme.success,
                  height: 5,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Elige qué tipo de deuda registrar.
class NewDebtSheet extends StatelessWidget {
  const NewDebtSheet({super.key});

  static Future<void> show(BuildContext context) => showAppSheet<void>(
    context: context,
    builder: (_) => const NewDebtSheet(),
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 20),
          const Text(
            'Nueva deuda',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          FadeSlideIn(
            index: 1,
            child: _KindOption(
              key: const Key('new-debt-loan'),
              icon: DebtKind.loan.icon,
              title: 'Me prestaron dinero',
              body:
                  'Préstamo, adelanto del banco, avance de tarjeta. Se suma '
                  'a tu saldo.',
              onTap: () {
                Navigator.pop(context);
                LoanSheet.show(context);
              },
            ),
          ),
          const SizedBox(height: 10),
          FadeSlideIn(
            index: 2,
            child: _KindOption(
              key: const Key('new-debt-owed'),
              icon: DebtKind.owed.icon,
              title: 'Alguien pagó por mí',
              body:
                  'Una comida, una compra con tarjeta de crédito. Es un gasto '
                  'que debo pagar.',
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AddExpenseScreen(startOnCredit: true),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _KindOption extends StatelessWidget {
  const _KindOption({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scaleTo: 0.98,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.background,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppTheme.danger.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppTheme.danger, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    body,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

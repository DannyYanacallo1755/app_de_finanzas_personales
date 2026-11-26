import 'package:contador/domain/models/debt.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/core/motion/animated_amount.dart';
import 'package:contador/ui/core/motion/animated_progress_bar.dart';
import 'package:contador/ui/core/motion/pressable.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/core/widgets/app_sheet.dart';
import 'package:contador/ui/core/widgets/payment_method_style.dart';
import 'package:contador/ui/core/widgets/section_label.dart';
import 'package:contador/ui/features/debts/views/contact_sheet.dart';
import 'package:contador/ui/features/debts/views/debt_style.dart';
import 'package:contador/ui/features/debts/views/loan_sheet.dart';
import 'package:contador/ui/features/debts/views/pay_debt_sheet.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Detalle de una deuda: cuánto falta, a quién y a qué cuenta pagarle, los
/// abonos (se pueden deshacer) y las acciones.
class DebtDetailSheet extends StatelessWidget {
  const DebtDetailSheet({super.key, required this.debtId});

  final String debtId;

  static Future<void> show(BuildContext context, String debtId) =>
      showAppSheet<void>(
        context: context,
        builder: (_) => DebtDetailSheet(debtId: debtId),
      );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final debt = provider.debtById(debtId);
    if (debt == null) {
      // Se borró mientras estaba abierta.
      return const SizedBox(height: 120);
    }
    final contact = provider.contactById(debt.contactId);
    final overdue = debt.isOverdue(provider.today);
    final color = debt.isOpen ? AppTheme.danger : AppTheme.success;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
        children: [
          const SheetHandle(),
          const SizedBox(height: 20),
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: color.withValues(alpha: 0.15),
                child: Icon(debt.kind.icon, color: color, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      debt.title,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      [
                        debt.kind.label,
                        if (debt.contactName != null) debt.contactName!,
                        debtDate(debt.date),
                      ].join(' · '),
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
          const SizedBox(height: 22),
          Text(
            switch (debt.status) {
              DebtStatus.open => 'FALTA PAGAR',
              DebtStatus.paid => 'PAGADA',
              DebtStatus.forgiven => 'PERDONADA',
            },
            style: TextStyle(
              color: color.withValues(alpha: 0.8),
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 2),
          AnimatedAmount(
            value: debt.isOpen ? debt.remaining : debt.paid,
            format: AppTheme.formatCurrency,
            style: TextStyle(
              color: color,
              fontSize: 32,
              fontWeight: FontWeight.bold,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 12),
          AnimatedProgressBar(
            value: debt.progress,
            color: AppTheme.success,
            height: 8,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pagado ${AppTheme.formatCurrency(debt.paid)} de ${AppTheme.formatCurrency(debt.amount)}',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
              if (debt.dueDate != null)
                Text(
                  overdue
                      ? 'Vencida ${debtDate(debt.dueDate!)}'
                      : 'Hasta ${debtDate(debt.dueDate!)}',
                  style: TextStyle(
                    color: overdue ? AppTheme.danger : AppTheme.textSecondary,
                    fontSize: 12,
                    fontWeight: overdue ? FontWeight.w700 : FontWeight.normal,
                  ),
                ),
            ],
          ),
          if (debt.installment != null) ...[
            const SizedBox(height: 4),
            Text(
              'Cuota de ${AppTheme.formatCurrency(debt.installment!.amount)} cada día ${debt.installment!.dayOfMonth}',
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
              ),
            ),
          ],

          // ── Acciones ────────────────────────────────────────────────
          const SizedBox(height: 20),
          if (debt.isOpen)
            ElevatedButton.icon(
              key: const Key('debt-pay'),
              onPressed: () => PayDebtSheet.show(context, debt),
              icon: const Icon(Icons.payments_rounded, size: 18),
              label: const Text('Abonar'),
            ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 4,
            children: [
              TextButton.icon(
                key: const Key('debt-edit'),
                onPressed: () => LoanSheet.show(context, existing: debt),
                icon: const Icon(Icons.edit_rounded, size: 16),
                label: const Text('Editar'),
              ),
              if (debt.status == DebtStatus.open)
                TextButton.icon(
                  key: const Key('debt-forgive'),
                  onPressed: () => _forgive(context, debt),
                  icon: const Icon(Icons.volunteer_activism_rounded, size: 16),
                  label: const Text('Me la perdonaron'),
                ),
              if (debt.status == DebtStatus.forgiven)
                TextButton.icon(
                  onPressed: () =>
                      _run(context, () => provider.reopenDebt(debt)),
                  icon: const Icon(Icons.undo_rounded, size: 16),
                  label: const Text('Reabrir'),
                ),
              if (debt.payments.isEmpty)
                TextButton.icon(
                  key: const Key('debt-delete'),
                  onPressed: () => _delete(context, debt),
                  style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                  label: const Text('Borrar'),
                ),
            ],
          ),

          // ── A quién pagarle ─────────────────────────────────────────
          if (contact != null) ...[
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: SectionLabel(
                    'PAGARLE A ${contact.name.toUpperCase()}',
                  ),
                ),
                TextButton(
                  onPressed: () => ContactSheet.show(context, initial: contact),
                  child: const Text('Editar'),
                ),
              ],
            ),
            if (contact.accounts.isEmpty)
              const Text(
                'Sin cuentas guardadas.',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
              ),
            for (final account in contact.accounts)
              AccountTile(account: account),
          ],

          // ── Abonos ──────────────────────────────────────────────────
          const SizedBox(height: 18),
          const SectionLabel('ABONOS'),
          const SizedBox(height: 8),
          if (debt.payments.isEmpty)
            const Text(
              'Aún no has abonado nada.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
            ),
          for (final p in debt.payments.reversed)
            _PaymentRow(
              key: Key('debt-payment-${p.id}'),
              payment: p,
              onUndo: () => _undo(context, debt, p),
            ),
          if (debt.note != null) ...[
            const SizedBox(height: 18),
            const SectionLabel('NOTA'),
            const SizedBox(height: 6),
            Text(
              debt.note!,
              style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }

  static Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
    } catch (e) {
      debugPrint('No se pudo cambiar la deuda: $e');
      messenger.showSnackBar(SnackBar(content: Text(debtErrorText(e))));
    }
  }

  static Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String body,
    required String action,
    bool destructive = false,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppTheme.cardBg,
          title: Text(
            title,
            style: const TextStyle(color: AppTheme.textPrimary),
          ),
          content: Text(
            body,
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
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                action,
                style: TextStyle(
                  color: destructive ? AppTheme.danger : AppTheme.primaryGlow,
                ),
              ),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _forgive(BuildContext context, Debt debt) async {
    final provider = context.read<AppProvider>();
    final ok = await _confirm(
      context,
      title: '¿Te la perdonaron?',
      body:
          'La deuda se cierra sin mover dinero. Faltaban '
          '${AppTheme.formatCurrency(debt.remaining)}.',
      action: 'Cerrar deuda',
    );
    if (ok && context.mounted) {
      await _run(context, () => provider.forgiveDebt(debt));
    }
  }

  Future<void> _undo(BuildContext context, Debt debt, DebtPayment p) async {
    final provider = context.read<AppProvider>();
    final ok = await _confirm(
      context,
      title: '¿Deshacer este abono?',
      body:
          'Los ${AppTheme.formatCurrency(p.amount)} vuelven a '
          '${p.method.label.toLowerCase()} y la deuda sube otra vez.',
      action: 'Deshacer',
      destructive: true,
    );
    if (ok && context.mounted) {
      await _run(context, () => provider.undoDebtPayment(debt, p.id));
    }
  }

  Future<void> _delete(BuildContext context, Debt debt) async {
    final provider = context.read<AppProvider>();
    final navigator = Navigator.of(context);
    var deleteExpense = true;
    if (debt.kind == DebtKind.owed) {
      final choice = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppTheme.cardBg,
          title: const Text(
            '¿Borrar esta deuda?',
            style: TextStyle(color: AppTheme.textPrimary),
          ),
          content: const Text(
            '¿También borras el gasto? Si lo dejas, queda como un gasto '
            'normal sin método.',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                'Cancelar',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Dejar el gasto'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                'Borrar ambos',
                style: TextStyle(color: AppTheme.danger),
              ),
            ),
          ],
        ),
      );
      if (choice == null) return;
      deleteExpense = choice;
    } else {
      final ok = await _confirm(
        context,
        title: '¿Borrar este préstamo?',
        body:
            'Se quitan los ${AppTheme.formatCurrency(debt.amount)} que '
            'entraron a tu saldo.',
        action: 'Borrar',
        destructive: true,
      );
      if (!ok) return;
    }
    if (!context.mounted) return;
    await _run(context, () async {
      await provider.deleteDebt(debt, deleteExpense: deleteExpense);
      navigator.pop();
    });
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({super.key, required this.payment, required this.onUndo});

  final DebtPayment payment;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final p = payment;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: p.method.color.withValues(alpha: 0.15),
            child: Icon(p.method.icon, color: p.method.color, size: 14),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppTheme.formatCurrency(p.amount),
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  [
                    debtDate(p.date),
                    p.method.label,
                    if (p.interest > 0)
                      '${AppTheme.formatCurrency(p.interest)} de intereses',
                  ].join(' · '),
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Pressable(
            semanticLabel: 'Deshacer abono',
            onTap: onUndo,
            child: const SizedBox(
              width: 44,
              height: 44,
              child: Icon(
                Icons.undo_rounded,
                color: AppTheme.textSecondary,
                size: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

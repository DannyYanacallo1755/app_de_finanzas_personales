import 'package:contador/domain/models/additional_income.dart';
import 'package:contador/domain/models/money_transfer.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/core/widgets/payment_method_style.dart';
import 'package:contador/ui/features/money/views/add_income_sheet.dart';
import 'package:contador/ui/features/money/views/move_money_sheet.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Efectivo y banco lado a lado: qué entró, qué se gastó y qué queda en cada
/// uno, con los ingresos extra y movimientos del mes y las acciones para
/// añadir más.
class WalletSheet extends StatelessWidget {
  const WalletSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => const WalletSheet(),
  );

  /// Abre la hoja de nuevo ingreso y lo guarda en el mes visible.
  static Future<void> addIncome(BuildContext context) async {
    final provider = context.read<AppProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final income = await AddIncomeSheet.show(context, date: provider.today);
    if (income == null) return;
    await _run(
      messenger,
      () => provider.addAdditionalIncome(provider.monthKey, income),
    );
  }

  /// Abre la hoja de mover dinero y guarda el movimiento en el mes visible.
  static Future<void> moveMoney(BuildContext context) async {
    final provider = context.read<AppProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final transfer = await MoveMoneySheet.show(
      context,
      date: provider.today,
      cashRemaining: provider.remainingByMethod(PaymentMethod.cash),
      bankRemaining: provider.remainingByMethod(PaymentMethod.bank),
    );
    if (transfer == null) return;
    await _run(
      messenger,
      () => provider.addTransfer(provider.monthKey, transfer),
    );
  }

  static Future<void> _run(
    ScaffoldMessengerState messenger,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (e) {
      debugPrint('No se pudo guardar: $e');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No se pudo guardar. Inténtalo de nuevo.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final incomes = provider.additionalIncomes;
    final transfers = provider.transfers;

    return FractionallySizedBox(
      heightFactor: 0.9,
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
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              children: [
                const Text(
                  'Efectivo y banco',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppTheme.formatMonth(provider.selectedMonth),
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final method in PaymentMethod.values) ...[
                      Expanded(
                        child: _SideColumn(method: method, provider: provider),
                      ),
                      if (method != PaymentMethod.values.last)
                        const SizedBox(width: 10),
                    ],
                  ],
                ),
                const SizedBox(height: 24),
                const _SectionLabel('INGRESOS EXTRA'),
                const SizedBox(height: 8),
                if (incomes.isEmpty)
                  const _EmptyLine('Ninguno este mes.')
                else
                  for (final income in incomes)
                    _IncomeRow(
                      key: Key('wallet-income-${income.id}'),
                      income: income,
                      onDelete: () => _confirmDelete(
                        context,
                        title: '¿Quitar ${income.label}?',
                        body:
                            'Se restan ${AppTheme.formatCurrency(income.amount)} '
                            'del saldo del mes.',
                        action: () => provider.removeAdditionalIncome(
                          provider.monthKey,
                          income.id,
                        ),
                      ),
                    ),
                const SizedBox(height: 20),
                const _SectionLabel('MOVIMIENTOS'),
                const SizedBox(height: 8),
                if (transfers.isEmpty)
                  const _EmptyLine('Ningún retiro ni depósito este mes.')
                else
                  for (final transfer in transfers)
                    _TransferRow(
                      key: Key('wallet-transfer-${transfer.id}'),
                      transfer: transfer,
                      onDelete: () => _confirmDelete(
                        context,
                        title: '¿Quitar este ${transfer.label.toLowerCase()}?',
                        body:
                            'El dinero vuelve a ${transfer.from.label.toLowerCase()}.',
                        action: () => provider.removeTransfer(
                          provider.monthKey,
                          transfer.id,
                        ),
                      ),
                    ),
              ],
            ),
          ),
          _Actions(
            onIncome: () => addIncome(context),
            onMove: () => moveMoney(context),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context, {
    required String title,
    required String body,
    required Future<void> Function() action,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        title: Text(title, style: const TextStyle(color: AppTheme.textPrimary)),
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
            key: const Key('wallet-delete-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Quitar',
              style: TextStyle(color: AppTheme.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _run(messenger, action);
  }
}

/// Una columna del libro: lo que entró, lo gastado y lo que queda.
class _SideColumn extends StatelessWidget {
  const _SideColumn({required this.method, required this.provider});

  final PaymentMethod method;
  final AppProvider provider;

  @override
  Widget build(BuildContext context) {
    final entered = provider.availableByMethod(method);
    final spent = provider.spentByMethod(method);
    final remaining = provider.remainingByMethod(method);
    final negative = remaining < 0;
    final color = method.color;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(method.icon, color: color, size: 16),
              const SizedBox(width: 6),
              Text(
                method.label,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'queda',
            style: TextStyle(
              color: AppTheme.textSecondary.withValues(alpha: 0.8),
              fontSize: 11,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '${negative ? '-' : ''}${AppTheme.formatCurrency(remaining.abs())}',
              style: TextStyle(
                color: negative ? AppTheme.danger : AppTheme.textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.bold,
                letterSpacing: -1,
              ),
            ),
          ),
          const SizedBox(height: 10),
          _MiniRow('entró', entered, AppTheme.income),
          _MiniRow('gastado', -spent, AppTheme.danger),
        ],
      ),
    );
  }
}

class _MiniRow extends StatelessWidget {
  const _MiniRow(this.label, this.amount, this.color);

  final String label;
  final double amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final sign = amount < 0 ? '-' : '+';
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11,
              ),
            ),
          ),
          Text(
            '$sign${AppTheme.formatCurrency(amount.abs())}',
            style: TextStyle(
              color: color.withValues(alpha: 0.85),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _IncomeRow extends StatelessWidget {
  const _IncomeRow({super.key, required this.income, required this.onDelete});

  final AdditionalIncome income;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final method = income.method;
    final date = income.date;
    return _LedgerRow(
      icon: method?.icon ?? Icons.attach_money_rounded,
      color: method?.color ?? AppTheme.income,
      title: income.label,
      subtitle: [
        if (date != null) AppTheme.formatDate(date),
        method?.label ?? 'Sin especificar',
      ].join(' · '),
      amount: '+${AppTheme.formatCurrency(income.amount)}',
      amountColor: AppTheme.income,
      onDelete: onDelete,
    );
  }
}

class _TransferRow extends StatelessWidget {
  const _TransferRow({
    super.key,
    required this.transfer,
    required this.onDelete,
  });

  final MoneyTransfer transfer;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return _LedgerRow(
      icon: transfer.isWithdrawal
          ? Icons.local_atm_rounded
          : Icons.savings_rounded,
      color: transfer.to.color,
      title: transfer.label,
      subtitle:
          '${AppTheme.formatDate(transfer.date)} · ${transfer.from.label} → ${transfer.to.label}',
      amount: AppTheme.formatCurrency(transfer.amount),
      amountColor: AppTheme.textPrimary,
      onDelete: onDelete,
    );
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.amountColor,
    required this.onDelete,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String amount;
  final Color amountColor;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: color.withValues(alpha: 0.15),
            child: Icon(icon, color: color, size: 15),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Text(
            amount,
            style: TextStyle(
              color: amountColor,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
          IconButton(
            tooltip: 'Quitar',
            onPressed: onDelete,
            icon: const Icon(
              Icons.close_rounded,
              color: AppTheme.textSecondary,
              size: 18,
            ),
          ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.onIncome, required this.onMove});

  final VoidCallback onIncome;
  final VoidCallback onMove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppTheme.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              key: const Key('wallet-add-income'),
              onPressed: onIncome,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Ingreso'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              key: const Key('wallet-move-money'),
              onPressed: onMove,
              icon: const Icon(Icons.swap_horiz_rounded, size: 18),
              label: const Text('Mover dinero'),
            ),
          ),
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

class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
    );
  }
}

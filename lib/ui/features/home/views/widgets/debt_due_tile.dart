part of '../home_screen.dart';

// ─── Cuota de una deuda en "Por pagar" ────────────────────────────────────────

/// Cuota pendiente de una deuda. Tocarla abre la hoja de abono con el monto
/// de la cuota; mantenerla presionada abre el detalle de la deuda.
class _DebtDueTile extends StatelessWidget {
  const _DebtDueTile({super.key, required this.due, required this.today});

  final DebtDue due;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final debt = due.debt;
    final day = DateTime(today.year, today.month, today.day);
    final date = DateTime(due.date.year, due.date.month, due.date.day);
    final status = date.isBefore(day)
        ? (label: 'Vencida', color: AppTheme.danger)
        : date == day
        ? (label: 'Vence hoy', color: AppTheme.warning)
        : (label: 'Próxima', color: AppTheme.textSecondary);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Pressable(
        key: Key('due-pay-${debt.id}-${due.monthKey}'),
        scaleTo: 0.98,
        onTap: () => PayDebtSheet.show(context, debt, suggested: due.amount),
        child: GestureDetector(
          onLongPress: () => DebtDetailSheet.show(context, debt.id),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            decoration: BoxDecoration(
              color: AppTheme.cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: due.isDue
                    ? status.color.withValues(alpha: 0.35)
                    : AppTheme.border,
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: AppTheme.danger.withValues(alpha: 0.15),
                  child: const Icon(
                    Icons.handshake_rounded,
                    color: AppTheme.danger,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cuota · ${debt.contactName ?? debt.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${AppTheme.formatDate(due.date)} · ${status.label}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: status.color, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  AppTheme.formatCurrency(due.amount),
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.textSecondary,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

part of '../home_screen.dart';

// ─── Préstamo recibido o abono, en las listas del mes ─────────────────────────

/// Fila de un préstamo recibido (+) o un abono a una deuda (−). No es un
/// gasto: tocarla abre la deuda.
class _DebtMovementTile extends StatelessWidget {
  const _DebtMovementTile({required this.movement});

  final DebtMovement movement;

  @override
  Widget build(BuildContext context) {
    final m = movement;
    final incoming = m.isIncoming;
    final color = incoming ? AppTheme.income : AppTheme.danger;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Pressable(
        key: Key('debt-movement-${m.id}'),
        scaleTo: 0.98,
        onTap: () => DebtDetailSheet.show(context, m.debtId),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppTheme.cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: color.withValues(alpha: 0.15),
                child: Icon(
                  incoming ? Icons.south_west_rounded : Icons.handshake_rounded,
                  color: color,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${incoming ? 'Entró a' : 'Salió de'} '
                      '${m.method.label.toLowerCase()} · no es gasto',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${incoming ? '+' : '−'}${AppTheme.formatCurrency(m.amount.abs())}',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

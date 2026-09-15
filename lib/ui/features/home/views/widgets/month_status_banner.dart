part of '../home_screen.dart';

/// Aviso sobre el estado del mes que se está viendo: cerrado (con acceso al
/// resumen) o pasado y aún abierto (con acceso al cierre).
class _MonthStatusBanner extends StatelessWidget {
  const _MonthStatusBanner({required this.provider});

  final AppProvider provider;

  @override
  Widget build(BuildContext context) {
    final closed = provider.isSelectedMonthClosed;
    if (!closed && (provider.isCurrentMonth || provider.budget == null)) {
      return const SizedBox.shrink();
    }
    final color = closed ? AppTheme.textSecondary : AppTheme.warning;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => MonthCloseSheet.show(context, provider.monthKey),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(closed ? Icons.lock_rounded : Icons.lock_open_rounded,
                    color: color, size: 15),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    closed
                        ? 'Mes cerrado · saldo final ${AppTheme.formatCurrency(provider.balance)}'
                        : 'Este mes sigue abierto',
                    style: TextStyle(
                        color: color,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  closed ? 'Ver resumen' : 'Cerrar mes',
                  style: const TextStyle(
                      color: AppTheme.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

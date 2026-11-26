part of '../home_screen.dart';

// ─── App Drawer ───────────────────────────────────────────────────────────────

class _AppDrawer extends StatelessWidget {
  final VoidCallback onHistory;
  final VoidCallback onCloseMonth;
  final VoidCallback onRecurring;
  final VoidCallback onDebts;
  final VoidCallback onCompare;
  final void Function(BuildContext ctx) onSettings;

  const _AppDrawer({
    required this.onHistory,
    required this.onCloseMonth,
    required this.onRecurring,
    required this.onDebts,
    required this.onCompare,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AppProvider>();
    return Drawer(
      width: 280,
      backgroundColor: AppTheme.cardBg,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ──────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.account_balance_wallet_rounded,
                        color: AppTheme.primary, size: 22),
                  ),
                  const SizedBox(height: 14),
                  const Text('Contador',
                      style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(AppTheme.formatMonth(p.selectedMonth),
                      style: const TextStyle(
                          color: AppTheme.textSecondary, fontSize: 13)),
                ],
              ),
            ),
            Container(height: 1, color: AppTheme.border),
            const SizedBox(height: 8),

            // ── Items ────────────────────────────────────────────────────
            _DrawerItem(
              icon: Icons.history_rounded,
              label: 'Historial',
              onTap: onHistory,
            ),
            _DrawerItem(
              icon: p.isSelectedMonthClosed
                  ? Icons.receipt_long_rounded
                  : Icons.event_available_rounded,
              label: p.isSelectedMonthClosed ? 'Resumen del mes' : 'Cerrar mes',
              onTap: onCloseMonth,
            ),
            _DrawerItem(
              icon: Icons.bar_chart_rounded,
              label: 'Comparar meses',
              onTap: onCompare,
            ),
            _DrawerItem(
              icon: Icons.event_repeat_rounded,
              label: 'Gastos esperados',
              onTap: onRecurring,
            ),
            if (p.debtsEnabled)
              _DrawerItem(
                icon: Icons.handshake_rounded,
                label: p.totalOwed > 0
                    ? 'Deudas · ${AppTheme.formatCurrency(p.totalOwed)}'
                    : 'Deudas',
                onTap: onDebts,
              ),
            _DrawerItem(
              icon: Icons.tune_rounded,
              label: 'Configuración',
              onTap: () => onSettings(context),
            ),

            const Spacer(),

            // ── Footer: resumen rápido ────────────────────────────────────
            if (p.available != 0 || p.totalSpent > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.background,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Resumen del mes',
                          style: TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.8)),
                      const SizedBox(height: 10),
                      _DrawerStat('Ingresos',
                          AppTheme.formatCurrency(p.totalIncome),
                          AppTheme.income),
                      const SizedBox(height: 6),
                      _DrawerStat('Gastado',
                          AppTheme.formatCurrency(p.totalSpent),
                          AppTheme.danger),
                      const SizedBox(height: 6),
                      _DrawerStat('Saldo',
                          AppTheme.formatCurrency(p.balance),
                          p.balance < 0 ? AppTheme.danger : AppTheme.income),
                      if (p.totalBudget > 0) ...[
                        const SizedBox(height: 6),
                        _DrawerStat(
                            p.isOverBudget ? 'Excedido' : 'Disponible',
                            AppTheme.formatCurrency(p.remaining.abs()),
                            p.isOverBudget
                                ? AppTheme.danger
                                : AppTheme.primary),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _DrawerItem(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppTheme.textSecondary, size: 18),
      ),
      title: Text(label,
          style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w500)),
      onTap: onTap,
    );
  }
}

class _DrawerStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _DrawerStat(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: const TextStyle(
                color: AppTheme.textSecondary, fontSize: 12)),
        Text(value,
            style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.bold)),
      ],
    );
  }
}

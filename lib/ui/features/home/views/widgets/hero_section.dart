part of '../home_screen.dart';

// ─── Hero Section ─────────────────────────────────────────────────────────────

class _HeroSection extends StatelessWidget {
  final AppProvider provider;
  const _HeroSection({required this.provider});

  @override
  Widget build(BuildContext context) {
    final carryOver = provider.carryOver;
    final totalIncome = provider.totalIncome;
    final available = provider.available;
    final spent = provider.totalSpent;
    final incomeRemaining =
        provider.balance; // saldo anterior + ingresos − gastado
    final hasBudget = provider.totalBudget > 0;
    final additionalCount = provider.additionalIncomes.length;

    // Solo hay quincena en curso cuando se ve el mes actual; en meses pasados
    // se muestra el mes completo.
    final int? currentFortnight = provider.activeFortnight;
    final byFortnight = provider.splitByFortnight && currentFortnight != null;
    final int activeFortnight = currentFortnight ?? 1;
    final fSpent = byFortnight
        ? provider.fortnightSpent(activeFortnight)
        : spent;
    final fBudget = byFortnight
        ? provider.fortnightBudget(activeFortnight)
        : provider.totalBudget;
    final fRemaining = byFortnight
        ? provider.fortnightRemaining(activeFortnight)
        : provider.remaining;
    final fRatio = byFortnight
        ? provider.fortnightProgressRatio(activeFortnight)
        : provider.progressRatio;
    final fIsOver = fRemaining < 0; // excedió el presupuesto

    // Color del presupuesto (solo afecta la sección de presupuesto, no el número grande)
    final Color budgetColor = fIsOver
        ? AppTheme.danger
        : fBudget > 0 && fRemaining / fBudget < 0.2
        ? AppTheme.warning
        : AppTheme.primary;

    final Color barColor = fIsOver
        ? AppTheme.danger
        : fRatio > 0.8
        ? AppTheme.warning
        : AppTheme.primary;

    // Color del número grande: basado en si el ingreso disponible es positivo o no
    final bool incomeIsNegative = incomeRemaining < 0;
    final Color incomeColor = incomeIsNegative
        ? AppTheme.danger
        : AppTheme.income;

    String budgetLabel;
    if (byFortnight) {
      final fn = activeFortnight == 1 ? '1ª quincena' : '2ª quincena';
      budgetLabel = fIsOver
          ? 'PRESUPUESTO EXCEDIDO · $fn'
          : 'PRESUPUESTO · $fn';
    } else {
      budgetLabel = fIsOver ? 'PRESUPUESTO EXCEDIDO' : 'PRESUPUESTO';
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MonthStatusBanner(provider: provider),
          // ── Etiqueta superior ──────────────────────────────────────────
          Text(
            'SALDO DISPONIBLE',
            style: TextStyle(
              color: AppTheme.textSecondary.withValues(alpha: 0.7),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 6),

          // ── Número grande = ingreso - gastado (baja al gastar) ────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    available != 0 || spent > 0
                        ? '${incomeIsNegative ? '-' : ''}${AppTheme.formatCurrency(incomeRemaining.abs())}'
                        : '—',
                    style: TextStyle(
                      color: incomeColor,
                      fontSize: 46,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -2,
                    ),
                  ),
                ),
              ),
              if (additionalCount > 0) ...[
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.income.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '+$additionalCount extra',
                      style: TextStyle(
                        color: AppTheme.income.withValues(alpha: 0.85),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),

          // ── Desglose: saldo anterior + ingresos − gastado ──────────────
          if (available != 0 || spent > 0) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 10,
              runSpacing: 2,
              children: [
                if (carryOver != 0)
                  _HeroFigure(
                    label: 'saldo anterior',
                    amount: carryOver,
                    color: carryOver < 0 ? AppTheme.danger : AppTheme.income,
                  ),
                if (totalIncome > 0)
                  _HeroFigure(
                    label: 'ingresos',
                    amount: totalIncome,
                    color: AppTheme.textSecondary,
                  ),
                if (spent > 0)
                  _HeroFigure(
                    label: 'gastado',
                    amount: -spent,
                    color: AppTheme.danger,
                  ),
                if (provider.expectedPendingTotal > 0)
                  _HeroFigure(
                    label: 'esperados por pagar',
                    amount: -provider.expectedPendingTotal,
                    color: AppTheme.warning,
                  ),
              ],
            ),
          ],

          // ── Efectivo / banco ──────────────────────────────────────────
          if (provider.hasMethodBreakdown) ...[
            const SizedBox(height: 12),
            InkWell(
              key: const Key('hero-wallet'),
              borderRadius: BorderRadius.circular(20),
              onTap: () => WalletSheet.show(context),
              child: Row(
                children: [
                  for (final method in PaymentMethod.values) ...[
                    Expanded(
                      child: _InfoPill(
                        icon: method.icon,
                        label: '${method.label} · queda',
                        value: AppTheme.formatCurrency(
                          provider.remainingByMethod(method),
                        ),
                        color: method.color,
                      ),
                    ),
                    if (method != PaymentMethod.values.last)
                      const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ],

          // ── Acciones: ingreso y mover dinero ──────────────────────────
          const SizedBox(height: 12),
          Row(
            children: [
              _ActionChip(
                key: const Key('hero-add-income'),
                icon: Icons.add_rounded,
                label: 'Ingreso',
                color: AppTheme.income,
                onTap: () => WalletSheet.addIncome(context),
              ),
              const SizedBox(width: 8),
              _ActionChip(
                key: const Key('hero-move-money'),
                icon: Icons.swap_horiz_rounded,
                label: 'Mover dinero',
                color: AppTheme.textSecondary,
                onTap: () => WalletSheet.moveMoney(context),
              ),
            ],
          ),

          // ── Sección presupuesto (separada, independiente) ─────────────
          if (hasBudget) ...[
            const SizedBox(height: 20),
            Container(height: 1, color: AppTheme.border),
            const SizedBox(height: 16),

            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        budgetLabel,
                        style: TextStyle(
                          color: budgetColor.withValues(alpha: 0.7),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (fIsOver)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Icon(
                                Icons.warning_amber_rounded,
                                color: AppTheme.danger,
                                size: 18,
                              ),
                            ),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '${fIsOver ? '-' : ''}${AppTheme.formatCurrency(fRemaining.abs())}',
                                style: TextStyle(
                                  color: budgetColor,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: -1,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const BudgetSetupScreen(),
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppTheme.primary.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.edit_rounded,
                          color: AppTheme.primary,
                          size: 13,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Configurar',
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // ── Barra de progreso del presupuesto ─────────────────────
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: LinearProgressIndicator(
                value: fRatio.clamp(0.0, 1.0),
                minHeight: 7,
                backgroundColor: AppTheme.border,
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${(fRatio * 100).clamp(0, 999).toStringAsFixed(0)}% gastado · ${AppTheme.formatCurrency(fSpent)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'límite ${AppTheme.formatCurrency(fBudget)}',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),

            // ── Pills ─────────────────────────────────────────────────
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _InfoPill(
                    icon: Icons.remove_circle_outline_rounded,
                    label: byFortnight
                        ? 'Gastado ${activeFortnight == 1 ? '(1-15)' : '(16-fin)'}'
                        : 'Gastado',
                    value: AppTheme.formatCurrency(fSpent),
                    color: AppTheme.danger,
                  ),
                  const SizedBox(width: 8),
                  _InfoPill(
                    icon: Icons.account_balance_wallet_rounded,
                    label: byFortnight ? 'Presup. quincena' : 'Presupuesto',
                    value: AppTheme.formatCurrency(fBudget),
                    color: AppTheme.primary,
                  ),
                  if (byFortnight) ...[
                    const SizedBox(width: 8),
                    _InfoPill(
                      icon: Icons.calendar_today_rounded,
                      label: 'Total gastado mes',
                      value: AppTheme.formatCurrency(spent),
                      color: AppTheme.textSecondary,
                    ),
                  ],
                ],
              ),
            ),
          ] else ...[
            // Sin presupuesto: sólo botón configurar
            const SizedBox(height: 16),
            GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BudgetSetupScreen()),
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppTheme.primary.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.edit_rounded, color: AppTheme.primary, size: 13),
                    SizedBox(width: 6),
                    Text(
                      'Configurar presupuesto',
                      style: TextStyle(
                        color: AppTheme.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroFigure extends StatelessWidget {
  const _HeroFigure({
    required this.label,
    required this.amount,
    required this.color,
  });

  final String label;
  final double amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final sign = amount < 0 ? '-' : '+';
    return Text(
      '$sign${AppTheme.formatCurrency(amount.abs())} $label',
      style: TextStyle(color: color.withValues(alpha: 0.75), fontSize: 12),
    );
  }
}

/// Acción rápida del inicio con forma de píldora.
class _ActionChip extends StatelessWidget {
  const _ActionChip({
    super.key,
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
      color: AppTheme.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: color.withValues(alpha: 0.3)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 14),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _InfoPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 13),
          const SizedBox(width: 6),
          // Flexible: en pantallas estrechas las píldoras comparten el ancho.
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color.withValues(alpha: 0.65),
                    fontSize: 9,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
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

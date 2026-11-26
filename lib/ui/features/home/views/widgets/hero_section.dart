part of '../home_screen.dart';

// ─── Hero Section ─────────────────────────────────────────────────────────────

/// Parte superior del Dashboard: el saldo (con desglose, efectivo/banco y
/// acciones) y debajo el presupuesto del mes.
class _HeroSection extends StatelessWidget {
  final AppProvider provider;
  const _HeroSection({required this.provider});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MonthStatusBanner(provider: provider),
          _BalanceCard(provider: provider),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: _BudgetSection(provider: provider),
          ),
        ],
      ),
    );
  }
}

// ─── Saldo ───────────────────────────────────────────────────────────────────

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.provider});

  final AppProvider provider;

  @override
  Widget build(BuildContext context) {
    final carryOver = provider.carryOver;
    final totalIncome = provider.totalIncome;
    final spent = provider.totalSpent;
    final balance = provider.balance; // saldo anterior + ingresos − gastado
    final hasData = provider.available != 0 || spent > 0;
    final additionalCount = provider.additionalIncomes.length;
    final balanceColor = balance < 0 ? AppTheme.danger : AppTheme.income;

    // Sin caja: el saldo va directo sobre el fondo, como el resto del
    // Dashboard.
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'SALDO DISPONIBLE',
            style: TextStyle(
              color: AppTheme.textSecondary.withValues(alpha: 0.8),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 6),

          // ── Saldo: cuenta hasta el nuevo valor al cambiar ─────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: hasData
                      ? AnimatedAmount(
                          value: balance,
                          format: _signedCurrency,
                          style: TextStyle(
                            color: balanceColor,
                            fontSize: 44,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -2,
                          ),
                        )
                      : const Text(
                          '—',
                          style: TextStyle(
                            color: AppTheme.income,
                            fontSize: 44,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
              if (additionalCount > 0) ...[
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _Tag(
                    text: '+$additionalCount extra',
                    color: AppTheme.income,
                  ),
                ),
              ],
            ],
          ),

          // ── Desglose: saldo anterior + ingresos − gastado ──────────────
          if (hasData) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (carryOver != 0)
                  _DeltaChip(
                    amount: carryOver,
                    label: 'anterior',
                    color: carryOver < 0 ? AppTheme.danger : null,
                  ),
                if (totalIncome > 0)
                  _DeltaChip(amount: totalIncome, label: 'ingresos'),
                if (spent > 0)
                  _DeltaChip(
                    amount: -spent,
                    label: 'gastado',
                    color: AppTheme.danger,
                  ),
                if ((provider.budget?.debtIn ?? 0) > 0)
                  _DeltaChip(
                    amount: provider.budget!.debtIn,
                    label: 'préstamos',
                  ),
                if ((provider.budget?.debtOut ?? 0) > 0)
                  _DeltaChip(
                    amount: -provider.budget!.debtOut,
                    label: 'abonos',
                  ),
                if (provider.pendingTotal > 0)
                  _DeltaChip(
                    amount: -provider.pendingTotal,
                    label: 'por pagar',
                    color: AppTheme.warning,
                  ),
              ],
            ),
          ],

          // ── Efectivo / banco ──────────────────────────────────────────
          if (provider.hasMethodBreakdown) ...[
            const SizedBox(height: 14),
            Pressable(
              key: const Key('hero-wallet'),
              scaleTo: 0.98,
              semanticLabel: 'Efectivo y banco',
              onTap: () => WalletSheet.show(context),
              child: Row(
                children: [
                  for (final method in PaymentMethod.values) ...[
                    Expanded(
                      child: _MethodTile(
                        method: method,
                        remaining: provider.remainingByMethod(method),
                      ),
                    ),
                    if (method != PaymentMethod.values.last)
                      const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ],

          // ── Acciones (no en meses cerrados) ───────────────────────────
          if (!provider.isReadOnly) ...[
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _RoundAction(
                  key: const Key('hero-add-income'),
                  icon: Icons.add_rounded,
                  label: 'Ingreso',
                  color: AppTheme.income,
                  onTap: () => WalletSheet.addIncome(context),
                ),
                const _ActionDivider(),
                _RoundAction(
                  key: const Key('hero-move-money'),
                  icon: Icons.swap_horiz_rounded,
                  label: 'Mover',
                  color: AppTheme.textPrimary,
                  onTap: () => WalletSheet.moveMoney(context),
                ),
                if (provider.debtsEnabled) ...[
                  const _ActionDivider(),
                  _RoundAction(
                    key: const Key('hero-debt'),
                    icon: Icons.attach_money_rounded,
                    label: 'Deber',
                    color: AppTheme.danger,
                    onTap: () => NewDebtSheet.show(context),
                  ),
                ],
              ],
            ),
          ],

          // ── Lo que debes ──────────────────────────────────────────────
          if (provider.openDebts.isNotEmpty) ...[
            const SizedBox(height: 14),
            _OwedLine(provider: provider),
          ],
        ],
      ),
    );
  }
}

/// `$1,234.56` o `-$1,234.56`.
String _signedCurrency(double amount) =>
    '${amount < 0 ? '-' : ''}${AppTheme.formatCurrency(amount.abs())}';

/// Pieza del desglose del saldo, p. ej. `+$1,800.00 ingresos`.
class _DeltaChip extends StatelessWidget {
  const _DeltaChip({required this.amount, required this.label, this.color});

  final double amount;
  final String label;

  /// Color del texto; sin él, gris secundario.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final sign = amount < 0 ? '−' : '+';
    final c = color ?? AppTheme.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$sign${AppTheme.formatCurrency(amount.abs())} $label',
        style: TextStyle(
          color: c.withValues(alpha: 0.9),
          fontSize: 11,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Lo que queda en efectivo o en banco, dentro de la tarjeta de saldo.
class _MethodTile extends StatelessWidget {
  const _MethodTile({required this.method, required this.remaining});

  final PaymentMethod method;
  final double remaining;

  @override
  Widget build(BuildContext context) {
    final color = remaining < 0 ? AppTheme.danger : method.color;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: method.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '${method.label} · queda',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: AnimatedAmount(
              value: remaining,
              format: _signedCurrency,
              style: TextStyle(
                color: color,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Acción rápida redonda, estilo Wallet de iOS: círculo de 52 px y etiqueta.
class _RoundAction extends StatelessWidget {
  const _RoundAction({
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
    return Pressable(
      scaleTo: 0.9,
      semanticLabel: label,
      onTap: onTap,
      child: SizedBox(
        width: 84,
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: color.withValues(
                  alpha: color == AppTheme.textPrimary ? 0.08 : 0.15,
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Debes $1,240 · 2 deudas ›": abre la pantalla de deudas. Se pone roja si
/// alguna está vencida.
class _OwedLine extends StatelessWidget {
  const _OwedLine({required this.provider});

  final AppProvider provider;

  @override
  Widget build(BuildContext context) {
    final count = provider.openDebts.length;
    final overdue = provider.hasOverdueDebt;
    final color = overdue ? AppTheme.danger : AppTheme.textSecondary;
    return Pressable(
      key: const Key('hero-owed'),
      scaleTo: 0.98,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const DebtsScreen()),
      ),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              overdue ? Icons.warning_amber_rounded : Icons.handshake_rounded,
              color: color,
              size: 15,
            ),
            const SizedBox(width: 6),
            Text('Debes ', style: TextStyle(color: color, fontSize: 13)),
            AnimatedAmount(
              value: provider.totalOwed,
              format: AppTheme.formatCurrency,
              style: TextStyle(
                color: overdue ? AppTheme.danger : AppTheme.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              ' · $count ${count == 1 ? 'deuda' : 'deudas'}'
              '${overdue ? ' · vencida' : ''}',
              style: TextStyle(color: color, fontSize: 13),
            ),
            Icon(Icons.chevron_right_rounded, color: color, size: 18),
          ],
        ),
      ),
    );
  }
}

/// Raya vertical fina entre las acciones redondas.
class _ActionDivider extends StatelessWidget {
  const _ActionDivider();

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 46, color: AppTheme.border);
}

/// Etiqueta pequeña con fondo tenue, p. ej. "+2 extra".
class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color.withValues(alpha: 0.85),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ─── Presupuesto ──────────────────────────────────────────────────────────────

class _BudgetSection extends StatelessWidget {
  const _BudgetSection({required this.provider});

  final AppProvider provider;

  void _openSetup(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const BudgetSetupScreen()),
  );

  @override
  Widget build(BuildContext context) {
    final readOnly = provider.isReadOnly;
    if (provider.totalBudget <= 0) {
      // Sin presupuesto: solo el botón para configurarlo.
      if (readOnly) return const SizedBox(height: 8);
      return Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Align(
          alignment: Alignment.centerLeft,
          child: _ConfigureButton(
            label: 'Configurar presupuesto',
            onTap: () => _openSetup(context),
          ),
        ),
      );
    }

    // Solo hay quincena en curso cuando se ve el mes actual; en meses pasados
    // se muestra el mes completo.
    final int? currentFortnight = provider.activeFortnight;
    final byFortnight = provider.splitByFortnight && currentFortnight != null;
    final int fortnight = currentFortnight ?? 1;
    final spent = provider.totalSpent;
    final fSpent = byFortnight ? provider.fortnightSpent(fortnight) : spent;
    final fBudget = byFortnight
        ? provider.fortnightBudget(fortnight)
        : provider.totalBudget;
    final fRemaining = byFortnight
        ? provider.fortnightRemaining(fortnight)
        : provider.remaining;
    final fRatio = byFortnight
        ? provider.fortnightProgressRatio(fortnight)
        : provider.progressRatio;
    final isOver = fRemaining < 0;

    final Color budgetColor = isOver
        ? AppTheme.danger
        : fBudget > 0 && fRemaining / fBudget < 0.2
        ? AppTheme.warning
        : AppTheme.primary;
    final Color barColor = isOver
        ? AppTheme.danger
        : fRatio > 0.8
        ? AppTheme.warning
        : AppTheme.primary;

    final fn = fortnight == 1 ? '1ª quincena' : '2ª quincena';
    final label = [
      isOver ? 'PRESUPUESTO EXCEDIDO' : 'PRESUPUESTO · QUEDA',
      if (byFortnight) fn,
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Aire de sobra entre el saldo y el presupuesto: los separa sin línea.
        const SizedBox(height: 36),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: budgetColor.withValues(alpha: 0.7),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (isOver)
                        const Padding(
                          padding: EdgeInsets.only(right: 4),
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
                          child: AnimatedAmount(
                            value: fRemaining,
                            format: _signedCurrency,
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
            if (!readOnly) ...[
              const SizedBox(width: 10),
              _RoundIconButton(
                key: const Key('budget-configure'),
                icon: Icons.edit_rounded,
                label: 'Configurar presupuesto',
                color: AppTheme.primaryGlow,
                onTap: () => _openSetup(context),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        AnimatedProgressBar(
          value: fRatio,
          color: barColor,
          background: AppTheme.border,
          height: 8,
        ),
        const SizedBox(height: 8),
        Row(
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
      ],
    );
  }
}

/// Botón redondo solo con ícono (44 px), del mismo estilo que las acciones
/// del saldo. [label] es lo que lee VoiceOver.
class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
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
    return Pressable(
      scaleTo: 0.9,
      semanticLabel: label,
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: AppTheme.primary.withValues(alpha: 0.15),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }
}

/// Botón "Configurar" del presupuesto: píldora con borde violeta y un área
/// de toque de al menos 44 px de alto.
class _ConfigureButton extends StatelessWidget {
  const _ConfigureButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        alignment: Alignment.center,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: AppTheme.cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.edit_rounded, color: AppTheme.primary, size: 13),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: AppTheme.primary,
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

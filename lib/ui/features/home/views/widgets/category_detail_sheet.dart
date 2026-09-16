part of '../home_screen.dart';

// ─── Detalle de una categoría ─────────────────────────────────────────────────

/// Todo lo gastado en una categoría durante el mes visible: cuánto, qué parte
/// del total, cómo va contra su presupuesto, en qué días cayó (el "trazo del
/// mes") y cada gasto agrupado por día.
class _CategoryDetailSheet extends StatelessWidget {
  final Category category;
  const _CategoryDetailSheet({required this.category});

  static Future<void> show(BuildContext context, Category category) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: AppTheme.cardBg,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        builder: (_) => _CategoryDetailSheet(category: category),
      );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final color = category.color;
    final expenses =
        provider.expenses.where((e) => e.categoryId == category.id).toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    final spent = expenses.fold(0.0, (s, e) => s + e.amount);
    final totalSpent = provider.totalSpent;
    final share = totalSpent > 0 ? spent / totalSpent : 0.0;
    final budget = provider.budgetForCategory(category.id);
    final month = provider.selectedMonth;
    final lastDay = MonthKey.lastDay(provider.monthKey).day;
    final today = provider.isCurrentMonth ? provider.today.day : null;

    // Gasto por día, para el trazo del mes.
    final byDay = <int, double>{};
    for (final e in expenses) {
      byDay[e.date.day] = (byDay[e.date.day] ?? 0) + e.amount;
    }

    return FractionallySizedBox(
      heightFactor: 0.92,
      child: Column(
        key: const Key('category-detail'),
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
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
              children: [
                // ── Cabecera ──────────────────────────────────────────
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: color.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Icon(category.icon, color: color, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            category.name,
                            style: const TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${expenses.length} '
                            '${expenses.length == 1 ? 'gasto' : 'gastos'} · '
                            '${AppTheme.formatMonth(month)}',
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // ── Cifra y parte del total ───────────────────────────
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    AppTheme.formatCurrency(spent),
                    style: TextStyle(
                      color: color,
                      fontSize: 44,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -2,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  totalSpent > 0
                      ? '${(share * 100).toStringAsFixed(0)}% de lo gastado '
                            'este mes'
                      : 'Nada gastado este mes',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 13,
                  ),
                ),
                if (budget > 0) ...[
                  const SizedBox(height: 14),
                  _BudgetLine(spent: spent, budget: budget, color: color),
                ],

                // ── Trazo del mes ─────────────────────────────────────
                const SizedBox(height: 24),
                const _SheetLabel('EN QUÉ DÍAS'),
                const SizedBox(height: 10),
                SizedBox(
                  height: 72,
                  child: CustomPaint(
                    key: const Key('category-trace'),
                    painter: _MonthTracePainter(
                      days: lastDay,
                      amounts: byDay,
                      color: color,
                      today: today,
                      labelStyle: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ),

                // ── Tres datos ────────────────────────────────────────
                if (expenses.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  _QuickFacts(expenses: expenses, color: color),
                ],

                // ── Listado por día ───────────────────────────────────
                const SizedBox(height: 24),
                const _SheetLabel('GASTO A GASTO'),
                const SizedBox(height: 4),
                if (expenses.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Sin gastos en esta categoría.',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  )
                else
                  _DayLedger(
                    expenses: expenses,
                    color: color,
                    fallbackName: category.name,
                    onTap: (e) => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AddExpenseScreen(existing: e),
                      ),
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

class _SheetLabel extends StatelessWidget {
  final String text;
  const _SheetLabel(this.text);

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

/// Gastado contra el presupuesto de la categoría.
class _BudgetLine extends StatelessWidget {
  final double spent;
  final double budget;
  final Color color;
  const _BudgetLine({
    required this.spent,
    required this.budget,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = (spent / budget).clamp(0.0, 1.0);
    final over = spent > budget;
    final barColor = over
        ? AppTheme.danger
        : ratio > 0.8
        ? AppTheme.warning
        : color;
    final diff = (budget - spent).abs();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 6,
            backgroundColor: barColor.withValues(alpha: 0.15),
            valueColor: AlwaysStoppedAnimation(barColor),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                'Presupuesto ${AppTheme.formatCurrency(budget)}',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                ),
              ),
            ),
            Text(
              over
                  ? 'excedido por ${AppTheme.formatCurrency(diff)}'
                  : 'quedan ${AppTheme.formatCurrency(diff)}',
              style: TextStyle(
                color: over ? AppTheme.danger : AppTheme.textSecondary,
                fontSize: 12,
                fontWeight: over ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// El trazo del mes: una marca por día, más alta cuanto más se gastó ese
/// día. Los días sin gasto quedan como un punto tenue; hoy se señala debajo.
class _MonthTracePainter extends CustomPainter {
  final int days;
  final Map<int, double> amounts;
  final Color color;
  final int? today;
  final TextStyle labelStyle;

  const _MonthTracePainter({
    required this.days,
    required this.amounts,
    required this.color,
    required this.today,
    required this.labelStyle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const labelH = 16.0;
    const gap = 3.0;
    final baseline = size.height - labelH - 8;
    final slot = size.width / days;
    final barW = (slot - gap).clamp(2.0, 10.0);
    final maxAmount = amounts.values.fold(0.0, (m, v) => v > m ? v : m);
    final maxH = baseline - 4;

    final base = Paint()
      ..color = color.withValues(alpha: 0.18)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, baseline), Offset(size.width, baseline), base);

    final dot = Paint()..color = color.withValues(alpha: 0.22);
    final bar = Paint()..color = color;

    for (var day = 1; day <= days; day++) {
      final cx = slot * (day - 0.5);
      final amount = amounts[day] ?? 0;
      if (amount <= 0 || maxAmount <= 0) {
        canvas.drawCircle(Offset(cx, baseline), 1.5, dot);
        continue;
      }
      final h = (amount / maxAmount * maxH).clamp(4.0, maxH);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - barW / 2, baseline - h, barW, h),
        Radius.circular(barW / 2),
      );
      canvas.drawRRect(rect, bar);
    }

    // Hoy: un anillo bajo la línea base.
    final t = today;
    if (t != null && t >= 1 && t <= days) {
      final ring = Paint()
        ..color = AppTheme.textPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawCircle(Offset(slot * (t - 0.5), baseline + 5), 2.5, ring);
    }

    // Etiquetas 1 · 15 · último día.
    for (final day in {1, 15, days}) {
      final painter = TextPainter(
        text: TextSpan(text: '$day', style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      var x = slot * (day - 0.5) - painter.width / 2;
      x = x.clamp(0.0, size.width - painter.width);
      painter.paint(canvas, Offset(x, size.height - labelH + 2));
    }
  }

  @override
  bool shouldRepaint(_MonthTracePainter old) =>
      old.days != days ||
      old.color != color ||
      old.today != today ||
      !mapEquals(old.amounts, amounts);
}

/// Mayor gasto, promedio y último, en tres fichas.
class _QuickFacts extends StatelessWidget {
  final List<Expense> expenses;
  final Color color;
  const _QuickFacts({required this.expenses, required this.color});

  @override
  Widget build(BuildContext context) {
    final biggest = expenses.reduce((a, b) => a.amount >= b.amount ? a : b);
    final total = expenses.fold(0.0, (s, e) => s + e.amount);
    final average = total / expenses.length;
    final latest =
        expenses.first; // ya ordenados del más reciente al más antiguo

    return Row(
      children: [
        Expanded(
          child: _Fact(
            label: 'Mayor',
            value: AppTheme.formatCurrency(biggest.amount),
            detail: biggest.description.isEmpty
                ? AppTheme.formatShortDate(biggest.date)
                : biggest.description,
            color: color,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Fact(
            label: 'Promedio',
            value: AppTheme.formatCurrency(average),
            detail: 'por gasto',
            color: color,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Fact(
            label: 'Último',
            value: AppTheme.formatShortDate(latest.date),
            detail: AppTheme.formatCurrency(latest.amount),
            color: color,
          ),
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  final String label;
  final String value;
  final String detail;
  final Color color;
  const _Fact({
    required this.label,
    required this.value,
    required this.detail,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color.withValues(alpha: 0.8),
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

/// Gastos agrupados por día, con el día en un riel a la izquierda.
class _DayLedger extends StatelessWidget {
  final List<Expense> expenses;
  final Color color;
  final String fallbackName;
  final void Function(Expense) onTap;
  const _DayLedger({
    required this.expenses,
    required this.color,
    required this.fallbackName,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Conserva el orden (del más reciente al más antiguo).
    final groups = <DateTime, List<Expense>>{};
    for (final e in expenses) {
      final day = DateTime(e.date.year, e.date.month, e.date.day);
      groups.putIfAbsent(day, () => []).add(e);
    }
    final dayFormat = DateFormat('EEE d', 'es_ES');

    return Column(
      children: [
        for (final entry in groups.entries)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Riel del día.
                SizedBox(
                  width: 44,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dayFormat.format(entry.key).replaceAll('.', ''),
                        style: TextStyle(
                          color: color,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        AppTheme.formatCurrencyCompact(
                          entry.value.fold(0.0, (s, e) => s + e.amount),
                        ),
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 2,
                  height: 20.0 + 40.0 * entry.value.length,
                  margin: const EdgeInsets.only(right: 12, top: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      for (final e in entry.value)
                        _LedgerLine(
                          key: Key('category-expense-${e.id}'),
                          expense: e,
                          fallbackName: fallbackName,
                          onTap: () => onTap(e),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _LedgerLine extends StatelessWidget {
  final Expense expense;
  final String fallbackName;
  final VoidCallback onTap;
  const _LedgerLine({
    super.key,
    required this.expense,
    required this.fallbackName,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final method = expense.paymentMethod;
    final time = DateFormat('HH:mm').format(expense.date);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: SizedBox(
        height: 40,
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    expense.description.isEmpty
                        ? fallbackName
                        : expense.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    [
                      time,
                      if (method != null) method.label,
                      if (expense.recurringId != null) 'Esperado',
                    ].join(' · '),
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (method != null) ...[
              Icon(method.icon, color: method.color, size: 13),
              const SizedBox(width: 6),
            ],
            Text(
              AppTheme.formatCurrency(expense.amount),
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

part of '../home_screen.dart';

// ─── Daily Activity ───────────────────────────────────────────────────────────

class _DailyActivity extends StatelessWidget {
  final AppProvider provider;
  const _DailyActivity({required this.provider});

  @override
  Widget build(BuildContext context) {
    final expenses = provider.expenses;
    if (expenses.isEmpty) return const SizedBox.shrink();

    final Map<int, double> byDay = {};
    for (final e in expenses) {
      byDay[e.date.day] = (byDay[e.date.day] ?? 0) + e.amount;
    }
    final maxAmount = byDay.values.reduce(math.max);
    final month = provider.selectedMonth;
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final today = DateTime.now();
    final isCurrentMonth =
        month.year == today.year && month.month == today.month;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text('Actividad del mes',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.bold)),
              ),
              Text(
                '${byDay.length} días con gasto',
                style: TextStyle(
                    color: AppTheme.textSecondary.withValues(alpha: 0.6),
                    fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _DayHeatmap(
            byDay: byDay,
            expenses: expenses,
            daysInMonth: daysInMonth,
            maxAmount: maxAmount,
            month: month,
            isCurrentMonth: isCurrentMonth,
            todayDay: today.day,
          ),
        ),
      ],
    );
  }
}

// ─── Day Heatmap ──────────────────────────────────────────────────────────────

class _DayHeatmap extends StatelessWidget {
  final Map<int, double> byDay;
  final List<Expense> expenses;
  final int daysInMonth;
  final double maxAmount;
  final DateTime month;
  final bool isCurrentMonth;
  final int todayDay;

  const _DayHeatmap({
    required this.byDay,
    required this.expenses,
    required this.daysInMonth,
    required this.maxAmount,
    required this.month,
    required this.isCurrentMonth,
    required this.todayDay,
  });

  @override
  Widget build(BuildContext context) {
    const weekLabels = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
    final offset = DateTime(month.year, month.month, 1).weekday - 1;
    final totalCells = offset + daysInMonth;
    final rows = (totalCells / 7).ceil();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: weekLabels
              .map((d) => Expanded(
                    child: Center(
                      child: Text(d,
                          style: TextStyle(
                              color: AppTheme.textSecondary.withValues(alpha: 0.35),
                              fontSize: 10,
                              fontWeight: FontWeight.w600)),
                    ),
                  ))
              .toList(),
        ),
        const SizedBox(height: 6),
        for (int row = 0; row < rows; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: List.generate(7, (col) {
                final idx = row * 7 + col;
                final day = idx - offset + 1;

                if (day < 1 || day > daysInMonth) {
                  return const Expanded(child: SizedBox());
                }

                final isFuture = isCurrentMonth && day > todayDay;
                final isToday = isCurrentMonth && day == todayDay;
                final amount = byDay[day] ?? 0.0;
                final intensity =
                    maxAmount > 0 ? (amount / maxAmount) : 0.0;
                final hasExpenses = amount > 0;

                Color bgColor;
                Color textColor;
                if (isFuture) {
                  bgColor = Colors.transparent;
                  textColor = AppTheme.textSecondary.withValues(alpha: 0.18);
                } else if (hasExpenses) {
                  bgColor =
                      AppTheme.primary.withValues(alpha: 0.12 + 0.65 * intensity);
                  textColor =
                      Colors.white.withValues(alpha: 0.5 + 0.5 * intensity);
                } else {
                  bgColor = AppTheme.surface.withValues(alpha: 0.45);
                  textColor = AppTheme.textSecondary.withValues(alpha: 0.3);
                }

                final date = DateTime(month.year, month.month, day);
                final dayExpenses =
                    expenses.where((e) => e.date.day == day).toList();

                return Expanded(
                  child: _BounceCell(
                    onTap: hasExpenses && !isFuture
                        ? () => _DayDetailSheet.show(
                            context, date, dayExpenses)
                        : null,
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Container(
                        margin: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: bgColor,
                          borderRadius: BorderRadius.circular(7),
                          border: isToday
                              ? Border.all(
                                  color: AppTheme.primary.withValues(alpha: 0.8),
                                  width: 1.5)
                              : null,
                        ),
                        child: Center(
                          child: Text(
                            '$day',
                            style: TextStyle(
                              color: textColor,
                              fontSize: 10,
                              fontWeight: hasExpenses
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }
}

// ─── Bounce Cell ──────────────────────────────────────────────────────────────

class _BounceCell extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _BounceCell({required this.child, this.onTap});

  @override
  State<_BounceCell> createState() => _BounceCellState();
}

class _BounceCellState extends State<_BounceCell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    // Se crea aquí y no de forma perezosa: si la celda nunca se toca,
    // dispose() crearía el controlador con el widget ya desactivado.
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 110),
    );
    _scale = Tween<double>(begin: 1.0, end: 0.72)
        .chain(CurveTween(curve: Curves.easeOut))
        .animate(_ctrl);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    return GestureDetector(
      onTapDown: (_) => _ctrl.forward(),
      onTapUp: (_) {
        _ctrl.reverse();
        widget.onTap!();
      },
      onTapCancel: () => _ctrl.reverse(),
      child: ScaleTransition(scale: _scale, child: widget.child),
    );
  }
}

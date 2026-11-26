part of '../home_screen.dart';

// ─── Calendario de meses ─────────────────────────────────────────────────────

/// Hoja con los 12 meses de un año para saltar directo a cualquiera. Cada
/// casilla muestra si el mes está cerrado (con su saldo final), sigue abierto,
/// es el actual o no tiene datos. Los meses futuros no se pueden abrir.
class _MonthCalendarSheet extends StatefulWidget {
  const _MonthCalendarSheet({required this.provider});

  final AppProvider provider;

  static Future<void> show(BuildContext context, AppProvider provider) =>
      showAppSheet<void>(
      context: context,
      builder: (_) => _MonthCalendarSheet(provider: provider),
      );

  @override
  State<_MonthCalendarSheet> createState() => _MonthCalendarSheetState();
}

class _MonthCalendarSheetState extends State<_MonthCalendarSheet> {
  late int _year = widget.provider.selectedMonth.year;
  Map<String, MonthlyBudget> _budgets = const {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final all = await context.read<BudgetRepository>().getAllBudgets();
      if (!mounted) return;
      setState(() => _budgets = {for (final b in all) b.monthKey: b});
    } catch (e) {
      debugPrint('No se pudieron cargar los meses: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  DateTime get _now => widget.provider.today;

  /// Primer año con datos (o el que se está viendo, si es anterior).
  int get _firstYear {
    var first = math.min(widget.provider.selectedMonth.year, _now.year);
    for (final key in _budgets.keys) {
      first = math.min(first, MonthKey.firstDay(key).year);
    }
    return first;
  }

  void _select(DateTime month) {
    Navigator.pop(context);
    widget.provider.changeMonth(month);
  }

  @override
  Widget build(BuildContext context) {
    final canGoBack = _year > _firstYear;
    final canGoForward = _year < _now.year;
    final selectedKey = widget.provider.monthKey;
    final closedInYear = [
      for (var m = 1; m <= 12; m++)
        if (_budgets[MonthKey.of(DateTime(_year, m))]?.closed ?? false)
          _budgets[MonthKey.of(DateTime(_year, m))]!,
    ];
    final yearBalance = closedInYear.fold<double>(
      0,
      (sum, b) => sum + (b.closingBalance ?? 0) - b.carryOver,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHandle(),
          const SizedBox(height: 18),

          // ── Año ─────────────────────────────────────────────────────────
          Row(
            children: [
              _YearArrow(
                icon: Icons.chevron_left_rounded,
                enabled: canGoBack,
                onTap: () => setState(() => _year--),
              ),
              Expanded(
                child: Column(
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: ScaleTransition(
                          scale: Tween(begin: 0.9, end: 1.0).animate(anim),
                          child: child,
                        ),
                      ),
                      child: Text(
                        '$_year',
                        key: ValueKey(_year),
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      closedInYear.isEmpty
                          ? 'Sin meses cerrados'
                          : '${closedInYear.length} '
                                '${closedInYear.length == 1 ? 'mes cerrado' : 'meses cerrados'}'
                                ' · ${_signed(yearBalance)} en el año',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              _YearArrow(
                icon: Icons.chevron_right_rounded,
                enabled: canGoForward,
                onTap: () => setState(() => _year++),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // ── Meses ───────────────────────────────────────────────────────
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.15,
            children: [
              for (var m = 1; m <= 12; m++)
                _monthTile(DateTime(_year, m), selectedKey),
            ],
          ),
          const SizedBox(height: 16),
          const _CalendarLegend(),
          if (!widget.provider.isCurrentMonth) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: () => _select(DateTime(_now.year, _now.month)),
                icon: const Icon(Icons.today_rounded, size: 18),
                label: const Text('Ir al mes actual'),
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.primaryGlow,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _monthTile(DateTime month, String selectedKey) {
    final key = MonthKey.of(month);
    final budget = _budgets[key];
    final status = _loading && budget == null
        ? (key.compareTo(MonthKey.of(_now)) > 0
              ? MonthStatus.future
              : key == MonthKey.of(_now)
              ? MonthStatus.current
              : MonthStatus.empty)
        : monthStatusOf(key, budget, _now);
    return _MonthTile(
      key: Key('calendar-month-$key'),
      label: DateFormat('MMM', 'es_ES').format(month).replaceAll('.', ''),
      status: status,
      closingBalance: budget?.closingBalance,
      selected: key == selectedKey,
      onTap: status == MonthStatus.future ? null : () => _select(month),
    );
  }
}

/// Monto con signo explícito y formato compacto: `+$120`, `−1.5k$`.
String _signed(double amount) {
  final sign = amount < 0 ? '−' : '+';
  return '$sign${AppTheme.formatCurrencyCompact(amount.abs())}';
}

class _YearArrow extends StatelessWidget {
  const _YearArrow({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: enabled ? AppTheme.surface : Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(
            icon,
            size: 22,
            color: enabled
                ? AppTheme.textPrimary
                : AppTheme.textSecondary.withValues(alpha: 0.3),
          ),
        ),
      ),
    );
  }
}

class _MonthTile extends StatelessWidget {
  const _MonthTile({
    super.key,
    required this.label,
    required this.status,
    required this.closingBalance,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final MonthStatus status;
  final double? closingBalance;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isFuture = status == MonthStatus.future;
    final balance = closingBalance;

    final Widget bottom = switch (status) {
      MonthStatus.closed when balance != null => Text(
        _signed(balance),
        style: TextStyle(
          color: balance < 0 ? AppTheme.danger : AppTheme.success,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
      MonthStatus.closed => const _TileCaption('Cerrado'),
      MonthStatus.openPast => const _TileCaption(
        'Sin cerrar',
        color: AppTheme.warning,
      ),
      MonthStatus.current => const _TileCaption(
        'Este mes',
        color: AppTheme.primaryGlow,
      ),
      MonthStatus.empty => const _TileCaption('Sin datos'),
      MonthStatus.future => const SizedBox.shrink(),
    };

    final Widget? badge = switch (status) {
      MonthStatus.closed => const Icon(
        Icons.lock_rounded,
        size: 13,
        color: AppTheme.textSecondary,
      ),
      MonthStatus.openPast => const Icon(
        Icons.lock_open_rounded,
        size: 13,
        color: AppTheme.warning,
      ),
      MonthStatus.current => Container(
        width: 7,
        height: 7,
        decoration: const BoxDecoration(
          color: AppTheme.primaryGlow,
          shape: BoxShape.circle,
        ),
      ),
      _ => null,
    };

    return Opacity(
      opacity: isFuture ? 0.3 : 1,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: selected
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppTheme.primary.withValues(alpha: 0.35),
                    AppTheme.primary.withValues(alpha: 0.1),
                  ],
                )
              : null,
          color: selected ? null : AppTheme.surface,
          border: Border.all(
            color: selected
                ? AppTheme.primaryGlow
                : status == MonthStatus.current
                ? AppTheme.primary.withValues(alpha: 0.5)
                : AppTheme.border,
            width: selected ? 1.5 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.35),
                    blurRadius: 16,
                    spreadRadius: -2,
                  ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          label.toUpperCase(),
                          style: TextStyle(
                            color: selected
                                ? AppTheme.textPrimary
                                : AppTheme.textPrimary.withValues(alpha: 0.85),
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      ?badge,
                    ],
                  ),
                  const Spacer(),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: bottom,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TileCaption extends StatelessWidget {
  const _TileCaption(this.text, {this.color = AppTheme.textSecondary});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
  );
}

class _CalendarLegend extends StatelessWidget {
  const _CalendarLegend();

  @override
  Widget build(BuildContext context) {
    Widget item(Widget icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11),
        ),
      ],
    );

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      runSpacing: 6,
      children: [
        item(
          const Icon(
            Icons.lock_rounded,
            size: 12,
            color: AppTheme.textSecondary,
          ),
          'Cerrado · solo lectura',
        ),
        item(
          const Icon(
            Icons.lock_open_rounded,
            size: 12,
            color: AppTheme.warning,
          ),
          'Sin cerrar · editable',
        ),
      ],
    );
  }
}

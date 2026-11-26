part of '../home_screen.dart';

// ─── History Tab ──────────────────────────────────────────────────────────────

class _HistoryTab extends StatefulWidget {
  final VoidCallback onBack;
  const _HistoryTab({required this.onBack});

  @override
  State<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<_HistoryTab> {
  final _searchController = TextEditingController();
  ExpenseFilter _filter = ExpenseFilter.empty;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _setQuery(String query) =>
      setState(() => _filter = _filter.withQuery(query));

  Future<void> _openFilters() async {
    final result = await _ExpenseFilterSheet.show(context, _filter);
    if (result != null) setState(() => _filter = result);
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() => _filter = ExpenseFilter.empty);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AppProvider>();
    final visible = _filter.apply(p.expenses);
    final visibleTotal = visible.fold(0.0, (s, e) => s + e.amount);

    // Préstamos y abonos del mes se ven junto a los gastos de su día (no
    // cuando se filtra: los filtros son de gastos).
    final movements = _filter.isActive
        ? const <DebtMovement>[]
        : p.debtMovements;
    final days = <DateTime>{
      for (final e in visible) DateTime(e.date.year, e.date.month, e.date.day),
      for (final m in movements)
        DateTime(m.date.year, m.date.month, m.date.day),
    }.toList()..sort((a, b) => b.compareTo(a));
    bool sameDay(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;
    final entries = [
      for (final day in days)
        (
          key: AppTheme.formatDate(day),
          value: visible.where((e) => sameDay(e.date, day)).toList(),
          movements: movements.where((m) => sameDay(m.date, day)).toList(),
        ),
    ];

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          backgroundColor: AppTheme.background,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppTheme.textSecondary,
              size: 18,
            ),
            onPressed: widget.onBack,
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Historial',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                AppTheme.formatMonth(p.selectedMonth),
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: _setQuery,
                    style: const TextStyle(color: AppTheme.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'Buscar gasto o categoría',
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: AppTheme.textSecondary,
                      ),
                      suffixIcon: _filter.query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(
                                Icons.close_rounded,
                                color: AppTheme.textSecondary,
                              ),
                              onPressed: () {
                                _searchController.clear();
                                _setQuery('');
                              },
                            ),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Badge(
                  isLabelVisible: _filter.extraCount > 0,
                  label: Text('${_filter.extraCount}'),
                  backgroundColor: AppTheme.primary,
                  child: IconButton.filledTonal(
                    key: const Key('history-filters'),
                    tooltip: 'Filtros',
                    onPressed: _openFilters,
                    icon: const Icon(Icons.tune_rounded),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (p.loading)
          const SliverFillRemaining(
            child: Center(
              child: CircularProgressIndicator(color: AppTheme.primary),
            ),
          )
        else if (p.expenses.isEmpty && p.debtMovements.isEmpty)
          const SliverFillRemaining(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.receipt_long_rounded,
                    size: 64,
                    color: AppTheme.surface,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Sin gastos este mes',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          )
        else if (visible.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.search_off_rounded,
                    size: 56,
                    color: AppTheme.surface,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Ningún gasto coincide',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 15,
                    ),
                  ),
                  TextButton(
                    onPressed: _clearFilters,
                    child: const Text(
                      'Limpiar filtros',
                      style: TextStyle(color: AppTheme.primary),
                    ),
                  ),
                ],
              ),
            ),
          )
        else ...[
          if (_filter.isActive)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  '${visible.length} de ${p.expenses.length} gastos · '
                  '${AppTheme.formatCurrency(visibleTotal)}',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          SliverList(
            delegate: SliverChildBuilderDelegate((context, i) {
              final entry = entries[i];
              final dayTotal = entry.value.fold(0.0, (s, e) => s + e.amount);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          entry.key,
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        if (dayTotal > 0)
                          Text(
                            '-${AppTheme.formatCurrency(dayTotal)}',
                            style: const TextStyle(
                              color: AppTheme.danger,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        for (final m in entry.movements)
                          _DebtMovementTile(movement: m),
                        ...entry.value.map(
                          (e) => ExpenseTile(
                            expense: e,
                            onTap: p.isReadOnly
                                ? null
                                : () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          AddExpenseScreen(existing: e),
                                    ),
                                  ),
                            onDelete: p.canDeleteExpense(e)
                                ? () => p.deleteExpense(e)
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }, childCount: entries.length),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }
}

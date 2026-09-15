part of '../home_screen.dart';

// ─── History Tab ──────────────────────────────────────────────────────────────

class _HistoryTab extends StatelessWidget {
  final VoidCallback onBack;
  const _HistoryTab({required this.onBack});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AppProvider>();

    final Map<String, List<dynamic>> grouped = {};
    for (final e in p.expenses) {
      grouped.putIfAbsent(AppTheme.formatDate(e.date), () => []).add(e);
    }

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          backgroundColor: AppTheme.background,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: AppTheme.textSecondary, size: 18),
            onPressed: onBack,
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Historial',
                  style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.bold)),
              Text(AppTheme.formatMonth(p.selectedMonth),
                  style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 12)),
            ],
          ),
        ),
        if (p.loading)
          const SliverFillRemaining(
              child: Center(
                  child:
                      CircularProgressIndicator(color: AppTheme.primary)))
        else if (p.expenses.isEmpty)
          SliverFillRemaining(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.receipt_long_rounded,
                      size: 64, color: AppTheme.surface),
                  const SizedBox(height: 16),
                  const Text('Sin gastos este mes',
                      style: TextStyle(
                          color: AppTheme.textSecondary, fontSize: 16)),
                ],
              ),
            ),
          )
        else
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, i) {
                final entries = grouped.entries.toList();
                final entry = entries[i];
                final dayTotal = entry.value
                    .fold(0.0, (s, e) => s + (e.amount as double));

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(entry.key,
                              style: const TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13)),
                          Text('-${AppTheme.formatCurrency(dayTotal)}',
                              style: const TextStyle(
                                  color: AppTheme.danger,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13)),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: entry.value
                            .map((e) => ExpenseTile(
                                  expense: e,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            AddExpenseScreen(existing: e)),
                                  ),
                                  onDelete: () => p.deleteExpense(e.id),
                                ))
                            .toList(),
                      ),
                    ),
                  ],
                );
              },
              childCount: grouped.length,
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }
}

part of '../home_screen.dart';

// ─── Dashboard ────────────────────────────────────────────────────────────────

class _DashboardTab extends StatelessWidget {
  final VoidCallback onShowHistory;
  final VoidCallback onOpenMenu;
  const _DashboardTab({required this.onShowHistory, required this.onOpenMenu});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AppProvider>();

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          backgroundColor: AppTheme.background,
          automaticallyImplyLeading: false,
          title: _MonthPicker(provider: p),
          actions: [
            IconButton(
              icon: const Icon(Icons.menu_rounded,
                  color: AppTheme.textSecondary),
              onPressed: onOpenMenu,
            ),
          ],
        ),
        if (p.loading)
          const SliverFillRemaining(
            child: Center(
                child: CircularProgressIndicator(color: AppTheme.primary)),
          )
        else
          SliverList(
            delegate: SliverChildListDelegate([
              // ── Hero ──────────────────────────────────────────────────
              _HeroSection(provider: p),

              // ── Por pagar ─────────────────────────────────────────────
              _ExpectedExpensesSection(provider: p),

              // ── Category bar chart ────────────────────────────────────
              if (p.budget?.useCategoryBudgets == true &&
                  p.budget!.categoryBudgets.isNotEmpty) ...[
                const SizedBox(height: 32),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Text('Por categorías',
                      style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 16),
                _CategoryBarChart(provider: p),
              ] else if (p.totalSpent > 0) ...[
                const SizedBox(height: 32),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text('Gastos del mes',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: AppTheme.textPrimary, fontSize: 17, fontWeight: FontWeight.bold)),
                      ),
                      Text('por categoría',
                          style: TextStyle(color: AppTheme.textSecondary.withValues(alpha: 0.6), fontSize: 12)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _SpendingBreakdown(provider: p),
              ],

              // ── Actividad del mes ─────────────────────────────────────
              if (p.totalSpent > 0) ...[
                const SizedBox(height: 32),
                _DailyActivity(provider: p),
              ],

              // ── Gastos recientes ───────────────────────────────────────
              const SizedBox(height: 32),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text('Gastos recientes',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.bold)),
                    ),
                    if (p.expenses.isNotEmpty)
                      TextButton(
                        onPressed: onShowHistory,
                        style: TextButton.styleFrom(
                            minimumSize: Size.zero,
                            padding: EdgeInsets.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                        child: const Text('Ver todos',
                            style: TextStyle(
                                color: AppTheme.primary, fontSize: 13)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              _RecentExpenses(provider: p),
              const SizedBox(height: 120),
            ]),
          ),
      ],
    );
  }
}

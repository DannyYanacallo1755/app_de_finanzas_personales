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
              icon: const Icon(
                Icons.menu_rounded,
                color: AppTheme.textSecondary,
              ),
              onPressed: onOpenMenu,
            ),
          ],
        ),
        SliverToBoxAdapter(
          // Al cambiar de mes el contenido se funde con el nuevo en lugar de
          // saltar; las secciones entran escalonadas.
          child: AnimatedSwitcher(
            duration: Motion.reduced(context) ? Duration.zero : Motion.medium,
            switchInCurve: Motion.enter,
            switchOutCurve: Motion.exit,
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [...previous, ?current],
            ),
            child: p.loading
                ? const _DelayedLoader(key: ValueKey('loading'))
                : Column(
                    key: ValueKey(p.monthKey),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _staggered([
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
                          child: Text(
                            'Por categorías',
                            style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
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
                                child: Text(
                                  'Gastos del mes',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Text(
                                'por categoría',
                                style: TextStyle(
                                  color: AppTheme.textSecondary.withValues(
                                    alpha: 0.6,
                                  ),
                                  fontSize: 12,
                                ),
                              ),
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
                              child: Text(
                                'Gastos recientes',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            if (p.expenses.isNotEmpty)
                              TextButton(
                                onPressed: onShowHistory,
                                style: TextButton.styleFrom(
                                  minimumSize: Size.zero,
                                  padding: EdgeInsets.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text(
                                  'Ver todos',
                                  style: TextStyle(
                                    color: AppTheme.primary,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      _RecentExpenses(provider: p),
                      const SizedBox(height: 120),
                    ]),
                  ),
          ),
        ),
      ],
    );
  }
}

/// Envuelve cada sección en un [FadeSlideIn] escalonado. Los separadores
/// ([SizedBox]) no cuentan como paso para que el ritmo sea parejo.
List<Widget> _staggered(List<Widget> children) {
  var step = 0;
  return [
    for (final child in children)
      if (child is SizedBox && child.child == null)
        child
      else
        FadeSlideIn(index: step++, child: child),
  ];
}

/// Indicador de carga que solo aparece si la carga tarda: un mes que sale de
/// la caché cambia sin parpadeo.
class _DelayedLoader extends StatefulWidget {
  const _DelayedLoader({super.key});

  @override
  State<_DelayedLoader> createState() => _DelayedLoaderState();
}

class _DelayedLoaderState extends State<_DelayedLoader> {
  bool _visible = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 320,
      child: AnimatedOpacity(
        opacity: _visible ? 1 : 0,
        duration: Motion.medium,
        child: const Center(
          child: CircularProgressIndicator(color: AppTheme.primary),
        ),
      ),
    );
  }
}

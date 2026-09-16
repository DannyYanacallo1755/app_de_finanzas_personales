part of '../home_screen.dart';

// ─── Spending Breakdown (carrusel por categoría sin límites) ──────────────────

class _SpendingBreakdown extends StatelessWidget {
  final AppProvider provider;
  const _SpendingBreakdown({required this.provider});

  @override
  Widget build(BuildContext context) {
    // Solo categorías con gasto > 0
    final cats =
        Category.defaults
            .where((c) => provider.spentByCategory(c.id) > 0)
            .toList()
          ..sort(
            (a, b) => provider
                .spentByCategory(b.id)
                .compareTo(provider.spentByCategory(a.id)),
          );

    if (cats.isEmpty) return const SizedBox.shrink();

    final total = provider.totalSpent;

    return SizedBox(
      height: 106,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        clipBehavior: Clip.none,
        itemCount: cats.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final cat = cats[i];
          final spent = provider.spentByCategory(cat.id);
          final pct = total > 0 ? (spent / total * 100) : 0.0;
          final barRatio = (pct / 100).clamp(0.0, 1.0);

          return Material(
            key: Key('category-card-${cat.id}'),
            color: AppTheme.cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: cat.color.withValues(alpha: 0.2)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _CategoryDetailSheet.show(context, cat),
              child: Container(
                width: 112,
                padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Icon + %
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: cat.color.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(cat.icon, color: cat.color, size: 13),
                        ),
                        const Spacer(),
                        Text(
                          '${pct.toStringAsFixed(0)}%',
                          style: TextStyle(
                            color: cat.color.withValues(alpha: 0.7),
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    // Importe gastado
                    Text(
                      AppTheme.formatCurrencyCompact(spent),
                      style: TextStyle(
                        color: cat.color,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      cat.name,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 10,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 7),
                    // Mini barra de proporción
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: barRatio,
                        minHeight: 3,
                        backgroundColor: cat.color.withValues(alpha: 0.12),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          cat.color.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

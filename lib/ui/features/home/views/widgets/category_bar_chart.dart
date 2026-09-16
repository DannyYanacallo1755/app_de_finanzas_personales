part of '../home_screen.dart';

// ─── Category Bar Chart ───────────────────────────────────────────────────────

class _CategoryBarChart extends StatelessWidget {
  final AppProvider provider;
  const _CategoryBarChart({required this.provider});

  @override
  Widget build(BuildContext context) {
    final cats = Category.defaults
        .where((c) => provider.budget!.categoryBudgets.containsKey(c.id))
        .toList();

    const barMaxH = 180.0;
    const barWidth = 70.0;

    return SizedBox(
      height: barMaxH + 76,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: cats.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final cat = cats[i];
          final budget = provider.budgetForCategory(cat.id);
          final spent = provider.spentByCategory(cat.id);
          final ratio = budget > 0 ? (spent / budget).clamp(0.0, 1.0) : 0.0;
          final isOver = budget > 0 && spent > budget;
          final pct = budget > 0
              ? '${(spent / budget * 100).toStringAsFixed(0)}%'
              : '—';
          final fillH = ratio * barMaxH;

          final Color barColor = isOver
              ? AppTheme.danger
              : ratio > 0.8
              ? AppTheme.warning
              : cat.color;

          return InkWell(
            key: Key('category-card-${cat.id}'),
            borderRadius: BorderRadius.circular(14),
            onTap: () => _CategoryDetailSheet.show(context, cat),
            child: SizedBox(
              width: barWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    budget > 0 ? AppTheme.formatCurrencyCompact(budget) : '',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Expanded(
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        Positioned.fill(
                          child: _DashedBar(
                            color: cat.color.withValues(alpha: 0.25),
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 700),
                          curve: Curves.easeOutCubic,
                          width: barWidth,
                          height: fillH.clamp(0, barMaxH),
                          decoration: BoxDecoration(
                            color: barColor.withValues(alpha: 0.82),
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        Positioned(
                          bottom: 8,
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: AppTheme.background.withValues(
                                alpha: 0.75,
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(cat.icon, color: barColor, size: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppTheme.formatCurrencyCompact(spent),
                    style: TextStyle(
                      color: isOver ? AppTheme.danger : AppTheme.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    pct,
                    style: TextStyle(
                      color: isOver ? AppTheme.danger : AppTheme.textSecondary,
                      fontSize: 11,
                      fontWeight: isOver ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    cat.name,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 10,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DashedBar extends StatelessWidget {
  final Color color;
  const _DashedBar({required this.color});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _DashedRectPainter(color: color));
  }
}

class _DashedRectPainter extends CustomPainter {
  final Color color;
  const _DashedRectPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    const dashLen = 5.0;
    const gapLen = 4.0;
    const r = 12.0;

    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width, size.height),
          const Radius.circular(r),
        ),
      );

    for (final metric in path.computeMetrics()) {
      double dist = 0;
      bool draw = true;
      while (dist < metric.length) {
        final len = draw ? dashLen : gapLen;
        if (draw) canvas.drawPath(metric.extractPath(dist, dist + len), paint);
        dist += len;
        draw = !draw;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRectPainter old) => old.color != color;
}

part of '../home_screen.dart';

// ─── Month Picker ─────────────────────────────────────────────────────────────

class _MonthPicker extends StatelessWidget {
  final AppProvider provider;
  const _MonthPicker({required this.provider});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () {
              final prev = DateTime(provider.selectedMonth.year,
                  provider.selectedMonth.month - 1);
              provider.changeMonth(prev);
            },
            child: const Icon(Icons.chevron_left_rounded,
                color: AppTheme.textSecondary, size: 18),
          ),
          const SizedBox(width: 6),
          // Tocar el mes abre el calendario para saltar a cualquier mes.
          GestureDetector(
            key: const Key('month-picker-open-calendar'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _MonthCalendarSheet.show(context, provider),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  AppTheme.formatMonth(provider.selectedMonth),
                  style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 3),
                const Icon(Icons.expand_more_rounded,
                    color: AppTheme.textSecondary, size: 16),
              ],
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () {
              final now = DateTime.now();
              final next = DateTime(provider.selectedMonth.year,
                  provider.selectedMonth.month + 1);
              if (next.isBefore(DateTime(now.year, now.month + 1))) {
                provider.changeMonth(next);
              }
            },
            child: const Icon(Icons.chevron_right_rounded,
                color: AppTheme.textSecondary, size: 18),
          ),
        ],
      ),
    );
  }
}

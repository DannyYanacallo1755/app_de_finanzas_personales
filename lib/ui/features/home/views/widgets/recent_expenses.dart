part of '../home_screen.dart';

// ─── Recent Expenses ──────────────────────────────────────────────────────────

class _RecentExpenses extends StatelessWidget {
  final AppProvider provider;
  const _RecentExpenses({required this.provider});

  @override
  Widget build(BuildContext context) {
    final expenses = provider.expenses.take(5).toList();

    if (expenses.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Column(
            children: [
              Icon(
                Icons.receipt_long_rounded,
                size: 48,
                color: AppTheme.surface,
              ),
              const SizedBox(height: 12),
              const Text(
                'Sin gastos este mes',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: expenses
            .map(
              (e) => ExpenseTile(
                expense: e,
                onTap: provider.isReadOnly
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AddExpenseScreen(existing: e),
                        ),
                      ),
                onDelete: provider.canDeleteExpense(e)
                    ? () => provider.deleteExpense(e)
                    : null,
              ),
            )
            .toList(),
      ),
    );
  }
}

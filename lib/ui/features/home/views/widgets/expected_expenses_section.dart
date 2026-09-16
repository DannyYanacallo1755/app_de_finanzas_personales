part of '../home_screen.dart';

// ─── Por pagar ────────────────────────────────────────────────────────────────

/// Gastos esperados del mes actual (y los del anterior sin pagar) que aún no
/// se registran. Los vencidos se registran confirmando el monto real (o se
/// omiten en su mes).
class _ExpectedExpensesSection extends StatelessWidget {
  final AppProvider provider;
  const _ExpectedExpensesSection({required this.provider});

  Future<void> _register(BuildContext context, ExpectedItem entry) async {
    final messenger = ScaffoldMessenger.of(context);
    // El diálogo se cierra antes de escribir: la UI no espera a la red.
    final result = await _ConfirmExpectedDialog.show(context, entry);
    if (result == null) return;
    try {
      if (result.skip) {
        await provider.skipExpected(entry);
      } else {
        await provider.confirmExpected(entry, result.amount);
      }
    } catch (e) {
      debugPrint('No se pudo registrar el gasto esperado: $e');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No se pudo registrar. Inténtalo de nuevo.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = provider.expectedItems;
    if (items.isEmpty) return const SizedBox.shrink();

    // Vencidos primero; dentro de cada grupo, por fecha.
    final sorted = [
      ...items.where((entry) => entry.isDue),
      ...items.where((entry) => !entry.isDue),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 32, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Por pagar',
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
                  AppTheme.formatCurrency(provider.expectedPendingTotal),
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          for (final entry in sorted)
            _ExpectedTile(
              // Un gasto mensual puede aparecer dos veces: vencido del mes
              // anterior y del mes actual.
              key: ValueKey('expected-${entry.item.id}-${entry.monthKey}'),
              entry: entry,
              today: provider.today,
              onRegister: () => _register(context, entry),
            ),
        ],
      ),
    );
  }
}

class _ExpectedTile extends StatelessWidget {
  final ExpectedItem entry;

  /// Fecha actual según el provider (no el reloj del sistema).
  final DateTime today;
  final VoidCallback onRegister;
  const _ExpectedTile({
    super.key,
    required this.entry,
    required this.today,
    required this.onRegister,
  });

  @override
  Widget build(BuildContext context) {
    final item = entry.item;
    final category = Category.findById(item.categoryId);
    final isToday =
        entry.date.year == today.year &&
        entry.date.month == today.month &&
        entry.date.day == today.day;
    final String status;
    final Color statusColor;
    if (!entry.isDue) {
      status = 'Próximo';
      statusColor = AppTheme.textSecondary;
    } else if (isToday) {
      status = 'Vence hoy';
      statusColor = AppTheme.warning;
    } else {
      status = 'Vencido';
      statusColor = AppTheme.danger;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: entry.isDue
              ? statusColor.withValues(alpha: 0.35)
              : AppTheme.border,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: category.color.withValues(alpha: 0.18),
            child: Icon(category.icon, color: category.color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.description.isEmpty ? category.name : item.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${AppTheme.formatDate(entry.date)} · $status',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: statusColor, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                AppTheme.formatCurrency(item.amount),
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (entry.isDue)
                TextButton(
                  key: Key('expected-register-${item.id}-${entry.monthKey}'),
                  onPressed: onRegister,
                  style: TextButton.styleFrom(
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Registrar',
                    style: TextStyle(
                      color: AppTheme.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Resultado del diálogo: omitir este mes o registrar con [amount].
typedef _ExpectedDecision = ({bool skip, double amount});

class _ConfirmExpectedDialog extends StatefulWidget {
  final ExpectedItem entry;
  const _ConfirmExpectedDialog({required this.entry});

  static Future<_ExpectedDecision?> show(
    BuildContext context,
    ExpectedItem entry,
  ) => showDialog<_ExpectedDecision>(
    context: context,
    builder: (_) => _ConfirmExpectedDialog(entry: entry),
  );

  @override
  State<_ConfirmExpectedDialog> createState() => _ConfirmExpectedDialogState();
}

class _ConfirmExpectedDialogState extends State<_ConfirmExpectedDialog> {
  late final TextEditingController _amount = TextEditingController(
    text: widget.entry.item.amount.toStringAsFixed(2),
  );
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _confirm() {
    final amount = double.tryParse(_amount.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Introduce un importe válido');
      return;
    }
    Navigator.pop<_ExpectedDecision>(context, (skip: false, amount: amount));
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.entry.item;
    final category = Category.findById(item.categoryId);

    return AlertDialog(
      backgroundColor: AppTheme.cardBg,
      title: Text(
        item.description.isEmpty ? category.name : item.description,
        style: const TextStyle(color: AppTheme.textPrimary),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Confirma el monto real que pagaste.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('expected-amount'),
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Monto',
              prefixText: r'$ ',
              errorText: _error,
            ),
            onSubmitted: (_) => _confirm(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop<_ExpectedDecision>(context, (
            skip: true,
            amount: 0,
          )),
          child: const Text(
            'Omitir este mes',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        ),
        TextButton(
          key: const Key('expected-confirm'),
          onPressed: _confirm,
          child: const Text(
            'Registrar',
            style: TextStyle(
              color: AppTheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

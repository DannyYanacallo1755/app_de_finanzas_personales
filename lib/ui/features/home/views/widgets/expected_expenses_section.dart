part of '../home_screen.dart';

// ─── Por pagar ────────────────────────────────────────────────────────────────

/// Gastos esperados del mes actual (y los del anterior sin pagar) que aún no
/// están pagados. Tocar uno abre su detalle: cuánto va pagado, los pagos
/// anotados y las acciones (registrar un pago o darlo por pagado).
class _ExpectedExpensesSection extends StatelessWidget {
  final AppProvider provider;
  const _ExpectedExpensesSection({required this.provider});

  @override
  Widget build(BuildContext context) {
    final items = provider.expectedItems;
    final dues = provider.dueInstallments;
    if (items.isEmpty && dues.isEmpty) return const SizedBox.shrink();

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
                  AppTheme.formatCurrency(provider.pendingTotal),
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
              onTap: () => _ExpectedDetailSheet.show(
                context,
                entry,
                ScaffoldMessenger.of(context),
              ),
            ),
          // Cuotas de deudas: vencidas primero, luego por fecha.
          for (final due in [
            ...dues.where((d) => d.isDue),
            ...dues.where((d) => !d.isDue),
          ])
            _DebtDueTile(
              key: ValueKey('due-${due.debt.id}-${due.monthKey}'),
              due: due,
              today: provider.today,
            ),
        ],
      ),
    );
  }
}

/// Estado visible de un esperado: etiqueta y color según su fecha.
({String label, Color color}) _statusOf(ExpectedItem entry, DateTime today) {
  final isToday =
      entry.date.year == today.year &&
      entry.date.month == today.month &&
      entry.date.day == today.day;
  if (!entry.isDue) return (label: 'Próximo', color: AppTheme.textSecondary);
  if (isToday) return (label: 'Vence hoy', color: AppTheme.warning);
  return (label: 'Vencido', color: AppTheme.danger);
}

/// Parte pagada del monto esperado, entre 0 y 1.
double _progressOf(ExpectedItem entry) {
  final amount = entry.item.amount;
  if (amount <= 0) return 1;
  return (entry.paid / amount).clamp(0.0, 1.0);
}

String _nameOf(ExpectedItem entry) => entry.item.description.isEmpty
    ? Category.findById(entry.item.categoryId).name
    : entry.item.description;

class _ExpectedTile extends StatelessWidget {
  final ExpectedItem entry;

  /// Fecha actual según el provider (no el reloj del sistema).
  final DateTime today;
  final VoidCallback onTap;
  const _ExpectedTile({
    super.key,
    required this.entry,
    required this.today,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final item = entry.item;
    final category = Category.findById(item.categoryId);
    final status = _statusOf(entry, today);
    final paid = entry.paid;
    final partial = paid > 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppTheme.cardBg,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: entry.isDue
                ? status.color.withValues(alpha: 0.35)
                : AppTheme.border,
          ),
        ),
        child: InkWell(
          key: Key('expected-register-${item.id}-${entry.monthKey}'),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: category.color.withValues(alpha: 0.18),
                      child: Icon(
                        category.icon,
                        color: category.color,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _nameOf(entry),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppTheme.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${AppTheme.formatDate(entry.date)} · '
                            '${status.label}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: status.color, fontSize: 12),
                          ),
                          if (partial)
                            Text(
                              'Pagado ${AppTheme.formatCurrency(paid)} de '
                              '${AppTheme.formatCurrency(item.amount)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          AppTheme.formatCurrency(
                            partial ? entry.remaining : item.amount,
                          ),
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (partial)
                          const Text(
                            'falta',
                            style: TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppTheme.textSecondary,
                      size: 20,
                    ),
                  ],
                ),
              ),
              // Línea de progreso pegada al borde inferior de la tarjeta.
              if (partial)
                LinearProgressIndicator(
                  key: Key('expected-progress-${item.id}-${entry.monthKey}'),
                  value: _progressOf(entry),
                  minHeight: 3,
                  backgroundColor: category.color.withValues(alpha: 0.15),
                  valueColor: AlwaysStoppedAnimation(category.color),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Detalle de un esperado ───────────────────────────────────────────────────

/// Hoja con el progreso del pago, los pagos anotados y las acciones. Se cierra
/// sola cuando el esperado deja de estar pendiente (se pagó o se omitió).
class _ExpectedDetailSheet extends StatefulWidget {
  final String itemId;
  final String monthKey;
  final ScaffoldMessengerState rootMessenger;
  const _ExpectedDetailSheet({
    required this.itemId,
    required this.monthKey,
    required this.rootMessenger,
  });

  static Future<void> show(
    BuildContext context,
    ExpectedItem entry,
    ScaffoldMessengerState rootMessenger,
  ) => showAppSheet<void>(
      context: context,
      builder: (_) => _ExpectedDetailSheet(
      itemId: entry.item.id,
      monthKey: entry.monthKey,
      rootMessenger: rootMessenger,
    ),
  );

  @override
  State<_ExpectedDetailSheet> createState() => _ExpectedDetailSheetState();
}

class _ExpectedDetailSheetState extends State<_ExpectedDetailSheet> {
  bool _busy = false;

  ExpectedItem? _find(AppProvider provider) {
    for (final entry in provider.expectedItems) {
      if (entry.item.id == widget.itemId && entry.monthKey == widget.monthKey) {
        return entry;
      }
    }
    return null;
  }

  /// Aviso tras cerrar el esperado: icono de estado, nombre y qué pasó, con
  /// "Deshacer" para recuperarlo si fue un error.
  void _notifyClosed(
    ScaffoldMessengerState messenger,
    AppProvider provider,
    ExpectedItem entry, {
    required IconData icon,
    required Color color,
    required String status,
  }) {
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 16),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _nameOf(entry),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    status,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () async {
            try {
              await provider.reopenExpected(entry);
            } catch (e) {
              debugPrint('No se pudo reabrir el gasto esperado: $e');
            }
          },
        ),
      ),
    );
  }

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    final messenger = widget.rootMessenger;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      debugPrint('No se pudo guardar el gasto esperado: $e');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No se pudo guardar. Inténtalo de nuevo.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pay(
    BuildContext context,
    AppProvider provider,
    ExpectedItem entry,
  ) async {
    final messenger = widget.rootMessenger;
    final result = await _PayDialog.show(context, entry);
    if (result == null || !context.mounted) return;
    await _run(context, () async {
      await provider.confirmExpected(entry, result.amount, close: result.close);
      if (result.close) {
        _notifyClosed(
          messenger,
          provider,
          entry,
          icon: Icons.check_circle_rounded,
          color: AppTheme.success,
          status: 'Pagado',
        );
      }
    });
  }

  Future<void> _skip(
    BuildContext context,
    AppProvider provider,
    ExpectedItem entry,
  ) async {
    final messenger = widget.rootMessenger;
    final paid = entry.paid;
    final name = _nameOf(entry);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        title: Text(
          paid > 0 ? '¿Dar por pagado $name?' : '¿Omitir $name este mes?',
          style: const TextStyle(color: AppTheme.textPrimary),
        ),
        content: Text(
          paid > 0
              ? 'Se anotaron ${AppTheme.formatCurrency(paid)} de '
                    '${AppTheme.formatCurrency(entry.item.amount)}. Dejará de '
                    'aparecer en Por pagar sin registrar más pagos.'
              : 'No se registrará ningún gasto y dejará de aparecer en Por '
                    'pagar hasta el próximo mes.',
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          TextButton(
            key: const Key('expected-skip-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              paid > 0 ? 'Dar por pagado' : 'Omitir',
              style: const TextStyle(color: AppTheme.warning),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await _run(context, () async {
      await provider.skipExpected(entry);
      _notifyClosed(
        messenger,
        provider,
        entry,
        icon: paid > 0 ? Icons.check_circle_rounded : Icons.event_busy_rounded,
        color: paid > 0 ? AppTheme.success : AppTheme.textSecondary,
        status: paid > 0 ? 'Pagado' : 'Omitido este mes',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final entry = _find(provider);
    if (entry == null) {
      // Dejó de estar pendiente: la hoja ya no tiene qué mostrar.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
      return const SizedBox(height: 120);
    }

    final item = entry.item;
    final category = Category.findById(item.categoryId);
    final status = _statusOf(entry, provider.today);
    final paid = entry.paid;
    final remaining = entry.remaining;
    final progress = _progressOf(entry);
    final covered = paid > 0 && remaining <= 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: const SheetHandle(),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: category.color.withValues(alpha: 0.18),
                child: Icon(category.icon, color: category.color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _nameOf(entry),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${AppTheme.formatDate(entry.date)} · ${status.label}',
                      style: TextStyle(color: status.color, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Cifra principal: lo que falta (o el monto esperado si no hay pagos).
          Text(
            covered
                ? 'Cubierto'
                : paid > 0
                ? 'Falta'
                : 'Monto esperado',
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 2),
          Text(
            AppTheme.formatCurrency(paid > 0 ? remaining : item.amount),
            style: TextStyle(
              color: covered ? AppTheme.success : AppTheme.textPrimary,
              fontSize: 40,
              fontWeight: FontWeight.bold,
              letterSpacing: -1.5,
            ),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              key: const Key('expected-progress'),
              value: progress,
              minHeight: 8,
              backgroundColor: category.color.withValues(alpha: 0.15),
              valueColor: AlwaysStoppedAnimation(category.color),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pagado ${AppTheme.formatCurrency(paid)} de '
                  '${AppTheme.formatCurrency(item.amount)}',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
              Text(
                '${(progress * 100).round()}%',
                style: TextStyle(
                  color: category.color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _PaymentsList(entry: entry),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              key: const Key('expected-pay'),
              onPressed: _busy ? null : () => _pay(context, provider, entry),
              child: Text(paid > 0 ? 'Registrar otro pago' : 'Registrar pago'),
            ),
          ),
          TextButton(
            key: const Key('expected-skip'),
            onPressed: _busy ? null : () => _skip(context, provider, entry),
            child: Text(
              paid > 0 ? 'Dar por pagado sin más pagos' : 'Omitir este mes',
              style: const TextStyle(color: AppTheme.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pagos anotados para el esperado en su mes.
class _PaymentsList extends StatelessWidget {
  final ExpectedItem entry;
  const _PaymentsList({required this.entry});

  @override
  Widget build(BuildContext context) {
    final repository = context.read<ExpenseRepository>();
    return FutureBuilder<List<Expense>>(
      // Se vuelve a leer cada vez que cambia lo pagado.
      key: ValueKey(entry.paid),
      future: repository.getMonth(entry.monthKey),
      builder: (context, snapshot) {
        final payments =
            (snapshot.data ?? const <Expense>[])
                .where((expense) => expense.recurringId == entry.item.id)
                .toList()
              ..sort((a, b) => a.date.compareTo(b.date));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'PAGOS ANOTADOS',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            if (payments.isEmpty)
              const Text(
                'Todavía ninguno.',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
              )
            else
              for (final payment in payments)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          AppTheme.formatDate(payment.date),
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Text(
                        AppTheme.formatCurrency(payment.amount),
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        );
      },
    );
  }
}

// ─── Diálogo de pago ──────────────────────────────────────────────────────────

/// Resultado del diálogo: registrar un pago de [amount], dándolo por pagado
/// si [close].
typedef _Payment = ({double amount, bool close});

class _PayDialog extends StatefulWidget {
  final ExpectedItem entry;
  const _PayDialog({required this.entry});

  static Future<_Payment?> show(BuildContext context, ExpectedItem entry) =>
      showDialog<_Payment>(
        context: context,
        builder: (_) => _PayDialog(entry: entry),
      );

  @override
  State<_PayDialog> createState() => _PayDialogState();
}

class _PayDialogState extends State<_PayDialog> {
  late final TextEditingController _amount = TextEditingController(
    text: widget.entry.remaining.toStringAsFixed(2),
  );
  String? _error;

  /// Si el usuario tocó el interruptor, manda su elección; si no, se da por
  /// pagado cuando el monto cubre lo que falta.
  bool? _closeOverride;

  double get _remaining => widget.entry.remaining;

  double? get _parsedAmount =>
      double.tryParse(_amount.text.replaceAll(',', '.'));

  bool get _close => _closeOverride ?? (_parsedAmount ?? 0) >= _remaining;

  @override
  void initState() {
    super.initState();
    _amount.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _confirm() {
    final amount = _parsedAmount;
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Introduce un importe válido');
      return;
    }
    Navigator.pop<_Payment>(context, (amount: amount, close: _close));
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final paid = entry.paid;
    final close = _close;

    return AlertDialog(
      backgroundColor: AppTheme.cardBg,
      title: const Text(
        'Registrar pago',
        style: TextStyle(color: AppTheme.textPrimary),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            paid > 0
                ? 'Faltan ${AppTheme.formatCurrency(_remaining)} de '
                      '${AppTheme.formatCurrency(entry.item.amount)}.'
                : entry.isDue
                ? 'Anota el monto real que pagaste.'
                : 'Aún no vence. Anota lo que pagas hoy.',
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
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
          const SizedBox(height: 8),
          SwitchListTile.adaptive(
            key: const Key('expected-close'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: close,
            onChanged: (value) => setState(() => _closeOverride = value),
            activeThumbColor: AppTheme.primary,
            title: const Text(
              'Dar por pagado',
              style: TextStyle(color: AppTheme.textPrimary, fontSize: 14),
            ),
            subtitle: Text(
              close
                  ? 'Deja de aparecer en Por pagar.'
                  : 'Queda abierto para anotar el resto después.',
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('expected-cancel'),
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Cancelar',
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

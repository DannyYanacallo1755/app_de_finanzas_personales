import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/category.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/core/widgets/payment_method_style.dart';
import 'package:contador/ui/features/recurring/view_models/recurring_expenses_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

/// Lista y edición de los gastos esperados: mensuales o de una sola vez.
class RecurringExpensesScreen extends StatelessWidget {
  const RecurringExpensesScreen({super.key});

  /// Fechas elegibles para un gasto único: desde el primer día del mes
  /// anterior (lo que aún se lista como vencido) hasta dentro de dos años.
  static ({DateTime first, DateTime last}) datePickerRange(DateTime today) => (
    first: DateTime(today.year, today.month - 1, 1),
    last: DateTime(today.year + 2, today.month, today.day),
  );

  /// [date] limitada a [first]..[last] (el selector falla fuera del rango).
  static DateTime clampDate(DateTime date, DateTime first, DateTime last) {
    if (date.isBefore(first)) return first;
    if (date.isAfter(last)) return last;
    return date;
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => RecurringExpensesViewModel(
        repository: context.read<RecurringExpenseRepository>(),
        onChanged: context.read<AppProvider>().refreshRecurring,
      )..load(),
      child: const _RecurringExpensesView(),
    );
  }
}

class _RecurringExpensesView extends StatelessWidget {
  const _RecurringExpensesView();

  /// Ejecuta [action] sin bloquear la UI y avisa si falla.
  static Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
    } catch (e) {
      debugPrint('No se pudo guardar el gasto esperado: $e');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No se pudo guardar. Inténtalo de nuevo.'),
        ),
      );
    }
  }

  Future<void> _create(
    BuildContext context,
    RecurringExpensesViewModel vm,
  ) async {
    final draft = await _RecurringForm.show(context);
    if (draft != null && context.mounted) {
      await _run(context, () => vm.create(draft));
    }
  }

  Future<void> _edit(
    BuildContext context,
    RecurringExpensesViewModel vm,
    RecurringExpense item,
  ) async {
    final draft = await _RecurringForm.show(context, initial: item.draft);
    if (draft != null && context.mounted) {
      await _run(context, () => vm.edit(item, draft));
    }
  }

  Future<void> _delete(
    BuildContext context,
    RecurringExpensesViewModel vm,
    RecurringExpense item,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        title: const Text(
          'Eliminar gasto esperado',
          style: TextStyle(color: AppTheme.textPrimary),
        ),
        content: const Text(
          'Los gastos ya registrados se mantienen.',
          style: TextStyle(color: AppTheme.textSecondary),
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
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Eliminar',
              style: TextStyle(color: AppTheme.danger),
            ),
          ),
        ],
      ),
    );
    if (confirm == true && context.mounted) {
      await _run(context, () => vm.delete(item));
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<RecurringExpensesViewModel>();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Gastos esperados',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('recurring-add'),
        onPressed: () => _create(context, vm),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Nuevo',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: vm.loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primary),
            )
          : vm.items.isEmpty
          ? const _EmptyState()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                  child: Text(
                    'Esperado cada mes: ${AppTheme.formatCurrency(vm.monthlyTotal)}',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ),
                for (final item in vm.items)
                  _RecurringTile(
                    key: ValueKey(item.id),
                    item: item,
                    currentMonth: vm.currentMonth,
                    onTap: () => _edit(context, vm, item),
                    onToggle: () => _run(context, () => vm.toggleActive(item)),
                    onReopen: () => _run(context, () => vm.reopen(item)),
                    onDelete: () => _delete(context, vm, item),
                  ),
              ],
            ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_repeat_rounded, size: 56, color: AppTheme.surface),
            SizedBox(height: 16),
            Text(
              'Sin gastos esperados',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Agrega luz, agua, arriendo o un pago puntual. Te avisaremos '
              'cuando toque pagarlo.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecurringTile extends StatelessWidget {
  const _RecurringTile({
    super.key,
    required this.item,
    required this.currentMonth,
    required this.onTap,
    required this.onToggle,
    required this.onReopen,
    required this.onDelete,
  });

  final RecurringExpense item;

  /// Mes actual (`yyyy-MM`), para saber si un gasto único ya pasó.
  final String currentMonth;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final VoidCallback onReopen;
  final VoidCallback onDelete;

  /// Ya se pagó (o se omitió) en el mes actual: se puede reabrir.
  bool get _doneThisMonth =>
      item.appliesTo(currentMonth) && item.isGeneratedFor(currentMonth);

  /// Estado de un gasto que ya no queda por pagar.
  String? get _doneLabel {
    final date = item.onDate;
    if (date == null) return _doneThisMonth ? 'Pagado este mes' : null;
    final month = MonthKey.of(date);
    if (item.isGeneratedFor(month)) return 'Registrado';
    if (month.compareTo(currentMonth) < 0) return 'Pasado';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final category = Category.findById(item.categoryId);
    final method = item.paymentMethod;
    final onDate = item.onDate;
    final doneLabel = _doneLabel;

    return Opacity(
      opacity: item.active && (doneLabel == null || _doneThisMonth) ? 1 : 0.5,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        // Material (no un Container con color) para que el ripple y el
        // fondo del ListTile pinten donde deben: Flutter avisa si el
        // ListTile solo tiene un DecoratedBox de por medio.
        child: Material(
          color: AppTheme.cardBg,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.border),
          ),
          child: ListTile(
            onTap: onTap,
            contentPadding: const EdgeInsets.only(left: 14, right: 4),
            leading: CircleAvatar(
              radius: 20,
              backgroundColor: category.color.withValues(alpha: 0.18),
              child: Icon(category.icon, color: category.color, size: 18),
            ),
            title: Text(
              item.description.isEmpty ? category.name : item.description,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              [
                if (onDate != null)
                  'Solo el ${AppTheme.formatDate(onDate)}'
                else ...[
                  'Cada mes',
                  'día ${item.dayOfMonth}',
                ],
                if (method != null) method.label,
                AppTheme.formatCurrency(item.amount),
                ?doneLabel,
              ].join(' · '),
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_doneThisMonth)
                  IconButton(
                    key: Key('recurring-reopen-${item.id}'),
                    tooltip: 'Reabrir este mes',
                    icon: const Icon(
                      Icons.replay_rounded,
                      color: AppTheme.primary,
                      size: 20,
                    ),
                    onPressed: onReopen,
                  ),
                Switch(value: item.active, onChanged: (_) => onToggle()),
                IconButton(
                  tooltip: 'Eliminar',
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppTheme.danger,
                    size: 20,
                  ),
                  onPressed: onDelete,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecurringForm extends StatefulWidget {
  const _RecurringForm({this.initial});

  final RecurringDraft? initial;

  static Future<RecurringDraft?> show(
    BuildContext context, {
    RecurringDraft? initial,
  }) {
    return showModalBottomSheet<RecurringDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _RecurringForm(initial: initial),
    );
  }

  @override
  State<_RecurringForm> createState() => _RecurringFormState();
}

class _RecurringFormState extends State<_RecurringForm> {
  late final TextEditingController _amount = TextEditingController(
    text: widget.initial?.amount.toStringAsFixed(2) ?? '',
  );
  late final TextEditingController _description = TextEditingController(
    text: widget.initial?.description ?? '',
  );
  late String _categoryId = widget.initial?.categoryId ?? 'home';
  late int _day = widget.initial?.dayOfMonth ?? DateTime.now().day;
  late PaymentMethod? _method = widget.initial?.paymentMethod;
  late bool _oneTime = widget.initial?.onDate != null;
  late DateTime _date = widget.initial?.onDate ?? _today;
  String? _amountError;

  static DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final range = RecurringExpensesScreen.datePickerRange(_today);
    // Una fecha guardada antigua se sigue mostrando en el campo; solo el
    // selector arranca dentro del rango.
    final picked = await showDatePicker(
      context: context,
      initialDate: RecurringExpensesScreen.clampDate(
        _date,
        range.first,
        range.last,
      ),
      firstDate: range.first,
      lastDate: range.last,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  void _submit() {
    final amount = double.tryParse(_amount.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      setState(() => _amountError = 'Introduce un importe válido');
      return;
    }
    HapticFeedback.lightImpact();
    Navigator.of(context).pop((
      amount: amount,
      categoryId: _categoryId,
      description: _description.text.trim(),
      // Un gasto único guarda también su día para quien lea "día N".
      dayOfMonth: _oneTime ? _date.day : _day,
      paymentMethod: _method,
      onDate: _oneTime ? DateTime(_date.year, _date.month, _date.day) : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.initial == null
                  ? 'Nuevo gasto esperado'
                  : 'Editar gasto esperado',
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('recurring-amount'),
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Importe esperado',
                prefixText: r'$ ',
                errorText: _amountError,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('recurring-description'),
              controller: _description,
              decoration: const InputDecoration(
                labelText: 'Descripción (ej: Luz)',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _categoryId,
              isExpanded: true,
              dropdownColor: AppTheme.cardBg,
              decoration: const InputDecoration(labelText: 'Categoría'),
              items: [
                for (final c in Category.defaults)
                  DropdownMenuItem(
                    value: c.id,
                    child: Row(
                      children: [
                        Icon(c.icon, color: c.color, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(c.name, overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                  ),
              ],
              onChanged: (value) =>
                  setState(() => _categoryId = value ?? _categoryId),
            ),
            const SizedBox(height: 16),
            const Text(
              'REPETICIÓN',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  key: const Key('repeat-monthly'),
                  label: const Text('Cada mes'),
                  selected: !_oneTime,
                  onSelected: (_) => setState(() => _oneTime = false),
                ),
                ChoiceChip(
                  key: const Key('repeat-once'),
                  label: const Text('Solo una vez'),
                  selected: _oneTime,
                  onSelected: (_) => setState(() => _oneTime = true),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_oneTime)
              InkWell(
                key: const Key('expected-date'),
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Fecha',
                    suffixIcon: Icon(Icons.calendar_today_rounded, size: 18),
                  ),
                  child: Text(
                    AppTheme.formatDate(_date),
                    style: const TextStyle(color: AppTheme.textPrimary),
                  ),
                ),
              )
            else ...[
              DropdownButtonFormField<int>(
                initialValue: _day,
                isExpanded: true,
                dropdownColor: AppTheme.cardBg,
                decoration: const InputDecoration(labelText: 'Día del mes'),
                items: [
                  for (var d = 1; d <= 31; d++)
                    DropdownMenuItem(value: d, child: Text('$d')),
                ],
                onChanged: (value) => setState(() => _day = value ?? _day),
              ),
              if (_day > 28)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'En meses más cortos toca el último día.',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            const Text(
              'MÉTODO DE PAGO',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Sin especificar'),
                  selected: _method == null,
                  onSelected: (_) => setState(() => _method = null),
                ),
                for (final method in PaymentMethod.values)
                  ChoiceChip(
                    avatar: Icon(method.icon, size: 16, color: method.color),
                    label: Text(method.label),
                    selected: _method == method,
                    onSelected: (_) => setState(() => _method = method),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                key: const Key('recurring-save'),
                onPressed: _submit,
                child: const Text('Guardar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

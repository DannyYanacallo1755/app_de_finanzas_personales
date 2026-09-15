part of '../home_screen.dart';

/// Filtros avanzados del historial: categorías, rango de monto y método de pago.
class _ExpenseFilterSheet extends StatefulWidget {
  const _ExpenseFilterSheet({required this.initial});

  final ExpenseFilter initial;

  static Future<ExpenseFilter?> show(
      BuildContext context, ExpenseFilter initial) {
    return showModalBottomSheet<ExpenseFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _ExpenseFilterSheet(initial: initial),
    );
  }

  @override
  State<_ExpenseFilterSheet> createState() => _ExpenseFilterSheetState();
}

class _ExpenseFilterSheetState extends State<_ExpenseFilterSheet> {
  late final Set<String> _categories = {...widget.initial.categoryIds};
  late final TextEditingController _min =
      TextEditingController(text: _format(widget.initial.minAmount));
  late final TextEditingController _max =
      TextEditingController(text: _format(widget.initial.maxAmount));
  late PaymentMethod? _method = widget.initial.paymentMethod;

  static String _format(double? value) =>
      value == null ? '' : value.toStringAsFixed(2);

  static double? _parse(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _toggleCategory(String id, bool selected) {
    setState(() {
      if (selected) {
        _categories.add(id);
      } else {
        _categories.remove(id);
      }
    });
  }

  void _apply() {
    Navigator.of(context).pop(ExpenseFilter(
      query: widget.initial.query,
      categoryIds: {..._categories},
      minAmount: _parse(_min.text),
      maxAmount: _parse(_max.text),
      paymentMethod: _method,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Filtrar gastos',
                style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            const _FilterLabel('CATEGORÍAS'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final cat in Category.defaults)
                  FilterChip(
                    avatar: Icon(cat.icon, size: 16, color: cat.color),
                    label: Text(cat.name),
                    selected: _categories.contains(cat.id),
                    onSelected: (selected) => _toggleCategory(cat.id, selected),
                    showCheckmark: false,
                    selectedColor: cat.color.withValues(alpha: 0.25),
                    backgroundColor: AppTheme.background,
                    labelStyle: const TextStyle(
                        color: AppTheme.textPrimary, fontSize: 12),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            const _FilterLabel('MONTO'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _min,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Mínimo', prefixText: r'$ '),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _max,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Máximo', prefixText: r'$ '),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const _FilterLabel('MÉTODO DE PAGO'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Todos'),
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
            const SizedBox(height: 24),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context)
                      .pop(ExpenseFilter(query: widget.initial.query)),
                  child: const Text('Limpiar',
                      style: TextStyle(color: AppTheme.textSecondary)),
                ),
                const Spacer(),
                ElevatedButton(
                  key: const Key('filters-apply'),
                  onPressed: _apply,
                  style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 28, vertical: 14)),
                  child: const Text('Aplicar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterLabel extends StatelessWidget {
  const _FilterLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppTheme.textSecondary,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.4,
      ),
    );
  }
}

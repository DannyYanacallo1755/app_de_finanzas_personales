import 'package:contador/domain/models/additional_income.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/features/money/views/method_selector.dart';
import 'package:flutter/material.dart';

/// Registra un ingreso aparte del base (una quincena, un bono…) indicando
/// dónde entró. Devuelve el ingreso o `null` si se canceló.
class AddIncomeSheet extends StatefulWidget {
  const AddIncomeSheet({super.key, required this.date});

  /// Fecha con la que se guarda el ingreso.
  final DateTime date;

  static const suggestions = ['Quincena', 'Bono', 'Reembolso', 'Venta'];

  static Future<AdditionalIncome?> show(
    BuildContext context, {
    required DateTime date,
  }) => showModalBottomSheet<AdditionalIncome>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => AddIncomeSheet(date: date),
  );

  @override
  State<AddIncomeSheet> createState() => _AddIncomeSheetState();
}

class _AddIncomeSheetState extends State<AddIncomeSheet> {
  final _label = TextEditingController();
  final _amount = TextEditingController();
  PaymentMethod? _method = PaymentMethod.bank;
  String? _labelError;
  String? _amountError;

  @override
  void dispose() {
    _label.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final label = _label.text.trim();
    final amount = double.tryParse(_amount.text.replaceAll(',', '.'));
    setState(() {
      _labelError = label.isEmpty ? 'Ponle un nombre' : null;
      _amountError = amount == null || amount <= 0
          ? 'Introduce un importe válido'
          : null;
    });
    if (_labelError != null || _amountError != null) return;
    Navigator.pop(
      context,
      AdditionalIncome(
        label: label,
        amount: amount!,
        method: _method,
        date: widget.date,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 12, 24, 24 + bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const _Handle(),
          const SizedBox(height: 20),
          const Text(
            'Nuevo ingreso',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Se suma al saldo de ${AppTheme.formatMonth(widget.date)}.',
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final suggestion in AddIncomeSheet.suggestions)
                ChoiceChip(
                  key: Key('income-suggestion-$suggestion'),
                  label: Text(suggestion),
                  selected: _label.text.trim() == suggestion,
                  selectedColor: AppTheme.income.withValues(alpha: 0.2),
                  onSelected: (_) => setState(() => _label.text = suggestion),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('income-label'),
            controller: _label,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Concepto',
              hintText: 'Quincena, bono, reembolso…',
              errorText: _labelError,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('income-amount'),
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
              color: AppTheme.income,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
            decoration: InputDecoration(
              labelText: 'Monto',
              prefixText: r'$ ',
              errorText: _amountError,
            ),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 20),
          const Text(
            '¿DÓNDE ENTRÓ?',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          MethodSelector(
            value: _method,
            allowNone: true,
            keyPrefix: 'income-method',
            onChanged: (method) => setState(() => _method = method),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            key: const Key('income-save'),
            onPressed: _save,
            child: const Text('Agregar ingreso'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: AppTheme.border,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

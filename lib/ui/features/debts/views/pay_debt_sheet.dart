import 'package:contador/domain/models/debt.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/core/motion/motion.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/core/widgets/app_sheet.dart';
import 'package:contador/ui/core/widgets/section_label.dart';
import 'package:contador/ui/features/debts/views/debt_style.dart';
import 'package:contador/ui/features/debts/views/loan_sheet.dart';
import 'package:contador/ui/features/money/views/method_selector.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Registra un abono a una deuda: cuánto, cuándo y de dónde sale.
class PayDebtSheet extends StatefulWidget {
  const PayDebtSheet({super.key, required this.debt, this.suggested});

  final Debt debt;

  /// Monto propuesto (p. ej. la cuota del mes); por defecto lo que falta.
  final double? suggested;

  static Future<Debt?> show(
    BuildContext context,
    Debt debt, {
    double? suggested,
  }) => showAppSheet<Debt>(
    context: context,
    builder: (_) => PayDebtSheet(debt: debt, suggested: suggested),
  );

  @override
  State<PayDebtSheet> createState() => _PayDebtSheetState();
}

class _PayDebtSheetState extends State<PayDebtSheet> {
  late final _amount = TextEditingController(
    text: (widget.suggested ?? widget.debt.remaining).toStringAsFixed(2),
  );
  PaymentMethod _method = PaymentMethod.bank;
  DateTime _date = DateTime.now();
  String? _amountError;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      locale: const Locale('es', 'ES'),
    );
    if (picked != null) {
      setState(
        () => _date = DateTime(picked.year, picked.month, picked.day, 12),
      );
    }
  }

  Future<void> _save() async {
    final amount = parseAmount(_amount.text);
    setState(
      () =>
          _amountError = amount == null ? 'Introduce un importe válido' : null,
    );
    if (amount == null) return;
    setState(() => _saving = true);
    final provider = context.read<AppProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final updated = await provider.payDebt(
        widget.debt,
        amount: amount,
        date: _date,
        method: _method,
      );
      navigator.pop(updated);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            updated.isOpen
                ? 'Abono registrado · faltan ${AppTheme.formatCurrency(updated.remaining)}'
                : '¡Deuda pagada!',
          ),
        ),
      );
    } catch (e) {
      debugPrint('No se pudo registrar el abono: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(debtErrorText(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final debt = widget.debt;
    final provider = context.watch<AppProvider>();
    final amount = parseAmount(_amount.text) ?? 0;
    final extra = amount - debt.remaining;
    final available = provider.isCurrentMonth
        ? provider.remainingByMethod(_method)
        : null;
    final short = available != null && amount > available + 0.005;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 12, 24, 24 + bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHandle(),
          const SizedBox(height: 20),
          Text(
            'Abonar a ${debt.contactName ?? debt.title}',
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Faltan ${AppTheme.formatCurrency(debt.remaining)} de ${AppTheme.formatCurrency(debt.amount)}.',
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              if (debt.installment != null &&
                  debt.installment!.amount < debt.remaining)
                ActionChip(
                  label: Text(
                    'Cuota ${AppTheme.formatCurrency(debt.installment!.amount)}',
                  ),
                  onPressed: () => setState(
                    () => _amount.text = debt.installment!.amount
                        .toStringAsFixed(2),
                  ),
                ),
              ActionChip(
                label: Text('Todo ${AppTheme.formatCurrency(debt.remaining)}'),
                onPressed: () => setState(
                  () => _amount.text = debt.remaining.toStringAsFixed(2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('pay-amount'),
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
            decoration: InputDecoration(
              labelText: 'Monto del abono',
              prefixText: r'$ ',
              errorText: _amountError,
            ),
          ),
          AnimatedSize(
            duration: Motion.medium,
            curve: Motion.enter,
            child: extra > 0.005
                ? _Notice(
                    icon: Icons.percent_rounded,
                    color: AppTheme.warning,
                    text:
                        'Pagas ${AppTheme.formatCurrency(extra)} más de lo que '
                        'falta: se registra como gasto en Intereses.',
                  )
                : const SizedBox(width: double.infinity),
          ),
          const SizedBox(height: 20),
          const SectionLabel('¿DE DÓNDE SALE?'),
          const SizedBox(height: 10),
          MethodSelector(
            value: _method,
            keyPrefix: 'pay-method',
            onChanged: (m) => setState(() => _method = m ?? _method),
          ),
          AnimatedSize(
            duration: Motion.medium,
            curve: Motion.enter,
            child: short
                ? _Notice(
                    icon: Icons.info_outline_rounded,
                    color: AppTheme.textSecondary,
                    text:
                        'En ${_method.label.toLowerCase()} te quedan '
                        '${AppTheme.formatCurrency(available)}; el saldo '
                        'quedará en negativo.',
                  )
                : const SizedBox(width: double.infinity),
          ),
          const SizedBox(height: 18),
          const SectionLabel('FECHA'),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key('pay-date'),
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_today_rounded, size: 16),
            label: Text(AppTheme.formatDate(_date)),
            style: OutlinedButton.styleFrom(
              alignment: Alignment.centerLeft,
              minimumSize: const Size.fromHeight(48),
              foregroundColor: AppTheme.textPrimary,
              side: const BorderSide(color: AppTheme.border),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            key: const Key('pay-save'),
            onPressed: _saving ? null : _save,
            child: const Text('Registrar abono'),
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

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(color: color, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

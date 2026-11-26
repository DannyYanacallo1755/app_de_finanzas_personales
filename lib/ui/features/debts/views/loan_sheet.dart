import 'package:contador/domain/models/debt.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/core/widgets/app_sheet.dart';
import 'package:contador/ui/core/widgets/section_label.dart';
import 'package:contador/ui/features/debts/views/debt_style.dart';
import 'package:contador/ui/features/debts/views/debt_terms_fields.dart';
import 'package:contador/ui/features/money/views/method_selector.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Registra (o edita) un préstamo: dinero que entra y queda como deuda.
/// Al editar un gasto que debo solo se muestran título y condiciones.
class LoanSheet extends StatefulWidget {
  const LoanSheet({super.key, this.existing});

  /// Deuda a editar; `null` = préstamo nuevo.
  final Debt? existing;

  static const suggestions = [
    'Préstamo',
    'Adelanto del banco',
    'Avance de tarjeta',
  ];

  static Future<Debt?> show(BuildContext context, {Debt? existing}) =>
      showAppSheet<Debt>(
        context: context,
        builder: (_) => LoanSheet(existing: existing),
      );

  @override
  State<LoanSheet> createState() => _LoanSheetState();
}

class _LoanSheetState extends State<LoanSheet> {
  final _termsKey = GlobalKey<DebtTermsFieldsState>();
  late final _title = TextEditingController(text: widget.existing?.title ?? '');
  late final _amount = TextEditingController(
    text: widget.existing?.amount.toStringAsFixed(2) ?? '',
  );
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  late PaymentMethod _method = widget.existing?.method ?? PaymentMethod.bank;
  late DateTime _date = widget.existing?.date ?? DateTime.now();
  late DebtTerms _terms;

  /// El usuario cambió (o quitó) el contacto en el selector. Si no, se
  /// conservan el id y el nombre guardados aunque el contacto ya no exista.
  bool _contactTouched = false;
  String? _titleError;
  String? _amountError;
  String? _installmentError;
  bool _saving = false;

  bool get _isOwed => widget.existing?.kind == DebtKind.owed;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final provider = context.read<AppProvider>();
    _terms = DebtTerms(
      contact: provider.contactById(e?.contactId),
      dueDate: e?.dueDate,
      installment: e?.installment,
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: now,
      locale: const Locale('es', 'ES'),
    );
    if (picked != null) {
      setState(
        () => _date = DateTime(picked.year, picked.month, picked.day, 12),
      );
    }
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final amount = parseAmount(_amount.text);
    final badInstallment =
        _termsKey.currentState?.hasInvalidInstallment ?? false;
    setState(() {
      _titleError = title.isEmpty ? 'Ponle un nombre' : null;
      _amountError = !_isOwed && amount == null
          ? 'Introduce un importe válido'
          : null;
      _installmentError = badInstallment ? 'Introduce un importe válido' : null;
    });
    if (_titleError != null || _amountError != null || badInstallment) return;

    setState(() => _saving = true);
    final provider = context.read<AppProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    try {
      final existing = widget.existing;
      final Debt saved;
      if (existing == null) {
        saved = await provider.createLoan(
          title: title,
          contact: _terms.contact,
          amount: amount!,
          date: _date,
          method: _method,
          dueDate: _terms.dueDate,
          installment: _terms.installment,
          note: note,
        );
      } else {
        final contact = _terms.contact;
        saved = await provider.updateDebt(
          existing,
          existing.copyWith(
            title: title,
            contactId: _contactTouched ? contact?.id : existing.contactId,
            contactName: _contactTouched ? contact?.name : existing.contactName,
            clearContact: _contactTouched && contact == null,
            amount: _isOwed ? existing.amount : amount,
            date: _isOwed ? existing.date : _date,
            method: _isOwed ? null : _method,
            dueDate: _terms.dueDate,
            clearDueDate: _terms.dueDate == null,
            installment: _terms.installment,
            clearInstallment: _terms.installment == null,
            note: note,
          ),
        );
      }
      navigator.pop(saved);
    } catch (e) {
      debugPrint('No se pudo guardar la deuda: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(debtErrorText(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final editing = widget.existing != null;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 12, 24, 24 + bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHandle(),
          const SizedBox(height: 20),
          Text(
            editing ? 'Editar deuda' : 'Me prestaron dinero',
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _isOwed
                ? 'El monto y la fecha se cambian desde su gasto.'
                : 'Se suma a tu saldo y queda como deuda por pagar.',
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 20),
          if (!editing) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in LoanSheet.suggestions)
                  ChoiceChip(
                    label: Text(s),
                    selected: _title.text.trim() == s,
                    selectedColor: AppTheme.danger.withValues(alpha: 0.18),
                    onSelected: (_) => setState(() => _title.text = s),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            key: const Key('loan-title'),
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Concepto',
              hintText: 'Préstamo, adelanto, avance…',
              errorText: _titleError,
            ),
          ),
          if (!_isOwed) ...[
            const SizedBox(height: 12),
            TextField(
              key: const Key('loan-amount'),
              controller: _amount,
              autofocus: !editing,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: const TextStyle(
                color: AppTheme.danger,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
              decoration: InputDecoration(
                labelText: 'Monto recibido',
                prefixText: r'$ ',
                errorText: _amountError,
              ),
            ),
            const SizedBox(height: 20),
            const SectionLabel('¿DÓNDE ENTRÓ?'),
            const SizedBox(height: 10),
            MethodSelector(
              value: _method,
              keyPrefix: 'loan-method',
              onChanged: (m) => setState(() => _method = m ?? _method),
            ),
            const SizedBox(height: 18),
            const SectionLabel('FECHA'),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('loan-date'),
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
          ],
          const SizedBox(height: 20),
          DebtTermsFields(
            key: _termsKey,
            value: _terms,
            installmentError: _installmentError,
            onChanged: (t) => setState(() {
              if (t.contact?.id != _terms.contact?.id) _contactTouched = true;
              _terms = t;
            }),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nota (opcional)'),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            key: const Key('loan-save'),
            onPressed: _saving ? null : _save,
            child: Text(editing ? 'Guardar cambios' : 'Registrar préstamo'),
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

/// Texto para el usuario de un error al guardar algo de una deuda.
String debtErrorText(Object error) => switch (error) {
  MonthClosedException() => MonthClosedException.message,
  DebtHasPaymentsException() => DebtHasPaymentsException.message,
  DebtLinkedExpenseException() => DebtLinkedExpenseException.message,
  ContactInUseException() => ContactInUseException.message,
  MonthNotStartedException() => MonthNotStartedException.message,
  DebtAmountBelowPaidException(:final paid) =>
    'Ya abonaste ${AppTheme.formatCurrency(paid)}: el monto no puede ser menor.',
  _ => 'No se pudo guardar. Inténtalo de nuevo.',
};

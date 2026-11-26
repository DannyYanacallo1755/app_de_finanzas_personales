import 'package:contador/domain/models/contact.dart';
import 'package:contador/domain/models/debt.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/core/motion/motion.dart';
import 'package:contador/ui/core/motion/pressable.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/core/widgets/app_sheet.dart';
import 'package:contador/ui/core/widgets/section_label.dart';
import 'package:contador/ui/features/debts/views/contact_sheet.dart';
import 'package:contador/ui/features/debts/views/debt_style.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// A quién se debe, fecha máxima y cuota mensual opcional de una deuda.
@immutable
class DebtTerms {
  const DebtTerms({this.contact, this.dueDate, this.installment});

  final Contact? contact;
  final DateTime? dueDate;
  final Installment? installment;
}

/// Campos comunes de una deuda: contacto, fecha máxima y cuota mensual.
/// Avisa cada cambio con [onChanged]. Si la cuota está activada pero su
/// monto no es válido, [DebtTerms.installment] es `null` y
/// [installmentError] lo indica.
class DebtTermsFields extends StatefulWidget {
  const DebtTermsFields({
    super.key,
    required this.value,
    required this.onChanged,
    this.installmentError,
  });

  final DebtTerms value;
  final ValueChanged<DebtTerms> onChanged;
  final String? installmentError;

  @override
  State<DebtTermsFields> createState() => DebtTermsFieldsState();
}

class DebtTermsFieldsState extends State<DebtTermsFields> {
  late bool _withInstallment = widget.value.installment != null;
  late final _amount = TextEditingController(
    text: widget.value.installment?.amount.toStringAsFixed(2) ?? '',
  );
  late int _day = widget.value.installment?.dayOfMonth ?? DateTime.now().day;

  /// La cuota está activada pero el monto no es válido.
  bool get hasInvalidInstallment =>
      _withInstallment && parseAmount(_amount.text) == null;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _emit({
    Contact? contact,
    bool clearContact = false,
    DateTime? due,
    bool clearDue = false,
  }) {
    final amount = parseAmount(_amount.text);
    widget.onChanged(
      DebtTerms(
        contact: clearContact ? null : contact ?? widget.value.contact,
        dueDate: clearDue ? null : due ?? widget.value.dueDate,
        installment: _withInstallment && amount != null
            ? Installment(amount: amount, dayOfMonth: _day)
            : null,
      ),
    );
  }

  Future<void> _pickContact() async {
    final result = await _ContactPickerSheet.show(context);
    if (result == null || !mounted) return;
    if (result.clear) {
      _emit(clearContact: true);
    } else {
      _emit(contact: result.contact);
    }
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: widget.value.dueDate ?? now.add(const Duration(days: 30)),
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 30),
      locale: const Locale('es', 'ES'),
      helpText: 'Fecha máxima de pago',
    );
    if (picked != null) _emit(due: picked);
  }

  @override
  Widget build(BuildContext context) {
    final contact = widget.value.contact;
    final due = widget.value.dueDate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('¿A QUIÉN LE DEBES?'),
        const SizedBox(height: 10),
        _FieldRow(
          key: const Key('debt-contact'),
          icon: contact?.kind.icon ?? Icons.person_add_alt_1_rounded,
          text: contact?.name ?? 'Elegir contacto (opcional)',
          muted: contact == null,
          onTap: _pickContact,
        ),
        const SizedBox(height: 18),
        const SectionLabel('FECHA MÁXIMA DE PAGO'),
        const SizedBox(height: 10),
        _FieldRow(
          key: const Key('debt-due'),
          icon: Icons.event_rounded,
          text: due == null ? 'Sin fecha (opcional)' : AppTheme.formatDate(due),
          muted: due == null,
          onTap: _pickDue,
          trailing: due == null
              ? null
              : IconButton(
                  tooltip: 'Quitar fecha',
                  onPressed: () => _emit(clearDue: true),
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: AppTheme.textSecondary,
                  ),
                ),
        ),
        const SizedBox(height: 10),
        SwitchListTile.adaptive(
          key: const Key('debt-installment-toggle'),
          contentPadding: EdgeInsets.zero,
          value: _withInstallment,
          activeTrackColor: AppTheme.primary,
          title: const Text(
            'Cuota mensual',
            style: TextStyle(color: AppTheme.textPrimary, fontSize: 14),
          ),
          subtitle: const Text(
            'Aparece cada mes en "Por pagar".',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
          ),
          onChanged: (v) {
            setState(() => _withInstallment = v);
            _emit();
          },
        ),
        AnimatedSize(
          duration: Motion.medium,
          curve: Motion.enter,
          alignment: Alignment.topCenter,
          child: !_withInstallment
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('debt-installment-amount'),
                          controller: _amount,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => _emit(),
                          decoration: InputDecoration(
                            labelText: 'Monto de la cuota',
                            prefixText: r'$ ',
                            errorText: widget.installmentError,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 110,
                        child: DropdownButtonFormField<int>(
                          initialValue: _day,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Día'),
                          dropdownColor: AppTheme.surface,
                          items: [
                            for (var d = 1; d <= 31; d++)
                              DropdownMenuItem(value: d, child: Text('$d')),
                          ],
                          onChanged: (d) {
                            if (d == null) return;
                            setState(() => _day = d);
                            _emit();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({
    super.key,
    required this.icon,
    required this.text,
    required this.muted,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String text;
  final bool muted;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      haptic: false,
      scaleTo: 0.98,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.only(left: 16, right: 4),
        decoration: BoxDecoration(
          color: AppTheme.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: AppTheme.primary.withValues(alpha: 0.8),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: muted ? AppTheme.textSecondary : AppTheme.textPrimary,
                  fontSize: 15,
                ),
              ),
            ),
            trailing ??
                const Padding(
                  padding: EdgeInsets.only(right: 10),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.textSecondary,
                    size: 18,
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// Lista de contactos para elegir uno, crear uno nuevo o quitar el elegido.
class _ContactPickerSheet extends StatelessWidget {
  const _ContactPickerSheet();

  static Future<({Contact? contact, bool clear})?> show(BuildContext context) =>
      showAppSheet<({Contact? contact, bool clear})>(
        context: context,
        builder: (_) => const _ContactPickerSheet(),
      );

  @override
  Widget build(BuildContext context) {
    final contacts = context.watch<AppProvider>().contacts;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '¿A quién le debes?',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            key: const Key('contact-picker-new'),
            leading: const CircleAvatar(
              backgroundColor: AppTheme.surface,
              child: Icon(Icons.add_rounded, color: AppTheme.primaryGlow),
            ),
            title: const Text(
              'Nuevo contacto',
              style: TextStyle(color: AppTheme.primaryGlow),
            ),
            onTap: () async {
              final navigator = Navigator.of(context);
              final created = await ContactSheet.show(context);
              if (created != null) {
                navigator.pop((contact: created, clear: false));
              }
            },
          ),
          for (final c in contacts)
            ListTile(
              key: Key('contact-picker-${c.id}'),
              leading: CircleAvatar(
                backgroundColor: AppTheme.surface,
                child: Icon(
                  c.kind.icon,
                  color: AppTheme.textSecondary,
                  size: 18,
                ),
              ),
              title: Text(
                c.name,
                style: const TextStyle(color: AppTheme.textPrimary),
              ),
              subtitle: c.accounts.isEmpty
                  ? null
                  : Text(
                      c.accounts.length == 1
                          ? c.accounts.single.bank
                          : '${c.accounts.length} cuentas',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
              onTap: () => Navigator.pop(context, (contact: c, clear: false)),
            ),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppTheme.surface,
              child: Icon(Icons.block_rounded, color: AppTheme.textSecondary),
            ),
            title: const Text(
              'Sin contacto',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
            onTap: () => Navigator.pop(context, (contact: null, clear: true)),
          ),
        ],
      ),
    );
  }
}

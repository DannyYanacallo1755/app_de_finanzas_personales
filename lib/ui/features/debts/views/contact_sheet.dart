import 'package:contador/domain/models/contact.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/core/motion/pressable.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/core/widgets/app_sheet.dart';
import 'package:contador/ui/core/widgets/section_label.dart';
import 'package:contador/ui/features/debts/views/debt_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

/// Crea o edita un contacto (persona, banco o tarjeta) con sus cuentas.
/// Devuelve el contacto guardado.
class ContactSheet extends StatefulWidget {
  const ContactSheet({super.key, this.initial});

  final Contact? initial;

  static Future<Contact?> show(BuildContext context, {Contact? initial}) =>
      showAppSheet<Contact>(
        context: context,
        builder: (_) => ContactSheet(initial: initial),
      );

  @override
  State<ContactSheet> createState() => _ContactSheetState();
}

class _AccountDraft {
  _AccountDraft([BankAccount? a])
    : id = a?.id,
      bank = TextEditingController(text: a?.bank ?? ''),
      number = TextEditingController(text: a?.number ?? ''),
      holder = TextEditingController(text: a?.holder ?? ''),
      idNumber = TextEditingController(text: a?.idNumber ?? ''),
      type = a?.type ?? AccountType.savings;

  final String? id;
  final TextEditingController bank;
  final TextEditingController number;
  final TextEditingController holder;
  final TextEditingController idNumber;
  AccountType type;

  bool get isEmpty => bank.text.trim().isEmpty && number.text.trim().isEmpty;

  BankAccount toAccount() => BankAccount(
    id: id,
    bank: bank.text.trim(),
    type: type,
    number: number.text.trim(),
    holder: _orNull(holder.text),
    idNumber: _orNull(idNumber.text),
  );

  void dispose() {
    bank.dispose();
    number.dispose();
    holder.dispose();
    idNumber.dispose();
  }
}

String? _orNull(String text) => text.trim().isEmpty ? null : text.trim();

class _ContactSheetState extends State<ContactSheet> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _note = TextEditingController(text: widget.initial?.note ?? '');
  late ContactKind _kind = widget.initial?.kind ?? ContactKind.person;
  late final List<_AccountDraft> _accounts = [
    for (final a in widget.initial?.accounts ?? const <BankAccount>[])
      _AccountDraft(a),
  ];
  String? _nameError;
  String? _accountError;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    for (final a in _accounts) {
      a.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final accounts = _accounts.where((a) => !a.isEmpty).toList();
    final incomplete = accounts.any(
      (a) => a.bank.text.trim().isEmpty || a.number.text.trim().isEmpty,
    );
    setState(() {
      _nameError = name.isEmpty ? 'Ponle un nombre' : null;
      _accountError = incomplete ? 'Cada cuenta necesita banco y número' : null;
    });
    if (_nameError != null || _accountError != null) return;
    setState(() => _saving = true);
    final provider = context.read<AppProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final saved = await provider.saveContact(
        Contact(
          id: widget.initial?.id ?? '',
          name: name,
          kind: _kind,
          note: _orNull(_note.text),
          accounts: [for (final a in accounts) a.toAccount()],
        ),
      );
      navigator.pop(saved);
    } catch (e) {
      debugPrint('No se pudo guardar el contacto: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No se pudo guardar. Inténtalo de nuevo.'),
        ),
      );
    }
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
          const SheetHandle(),
          const SizedBox(height: 20),
          Text(
            widget.initial == null ? 'Nuevo contacto' : 'Editar contacto',
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          SegmentedButton<ContactKind>(
            showSelectedIcon: false,
            segments: [
              for (final kind in ContactKind.values)
                ButtonSegment(
                  value: kind,
                  icon: Icon(kind.icon, size: 16),
                  label: Text(kind.label),
                ),
            ],
            selected: {_kind},
            onSelectionChanged: (s) => setState(() => _kind = s.first),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('contact-name'),
            controller: _name,
            autofocus: widget.initial == null,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Nombre',
              hintText: switch (_kind) {
                ContactKind.person => 'Juan Pérez',
                ContactKind.bank => 'Banco Pichincha',
                ContactKind.card => 'Tarjeta Visa',
              },
              errorText: _nameError,
            ),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              const Expanded(child: SectionLabel('CUENTAS PARA PAGARLE')),
              TextButton.icon(
                key: const Key('contact-add-account'),
                onPressed: () => setState(() => _accounts.add(_AccountDraft())),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Agregar'),
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.primaryGlow,
                ),
              ),
            ],
          ),
          if (_accounts.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Text(
                'Opcional: guarda su banco y número de cuenta para copiarlo '
                'al transferirle.',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
              ),
            ),
          for (var i = 0; i < _accounts.length; i++)
            _AccountEditor(
              key: ObjectKey(_accounts[i]),
              draft: _accounts[i],
              onChanged: () => setState(() {}),
              onRemove: () => setState(() => _accounts.removeAt(i).dispose()),
            ),
          if (_accountError != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _accountError!,
                style: const TextStyle(color: AppTheme.danger, fontSize: 12),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nota (opcional)'),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            key: const Key('contact-save'),
            onPressed: _saving ? null : _save,
            child: const Text('Guardar contacto'),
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

class _AccountEditor extends StatelessWidget {
  const _AccountEditor({
    super.key,
    required this.draft,
    required this.onChanged,
    required this.onRemove,
  });

  final _AccountDraft draft;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 14),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: draft.bank,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Banco',
                    isDense: true,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Quitar cuenta',
                onPressed: onRemove,
                icon: const Icon(
                  Icons.close_rounded,
                  color: AppTheme.textSecondary,
                  size: 18,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final type in AccountType.values)
                      ChoiceChip(
                        label: Text(type.label),
                        selected: draft.type == type,
                        selectedColor: AppTheme.primary.withValues(alpha: 0.2),
                        onSelected: (_) {
                          draft.type = type;
                          onChanged();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: draft.number,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9\- ]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Número de cuenta',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: draft.holder,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Titular (opcional)',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: draft.idNumber,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Cédula / RUC',
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Una cuenta del contacto con botón para copiar el número.
class AccountTile extends StatelessWidget {
  const AccountTile({super.key, required this.account});

  final BankAccount account;

  @override
  Widget build(BuildContext context) {
    final details = [
      account.type.label,
      if (account.holder != null) account.holder!,
      if (account.idNumber != null) 'CI ${account.idNumber}',
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.account_balance_rounded,
            color: AppTheme.bank,
            size: 18,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  account.bank,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  account.number,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  details,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Pressable(
            semanticLabel: 'Copiar número de cuenta',
            onTap: () {
              Clipboard.setData(ClipboardData(text: account.number));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Número de cuenta copiado')),
              );
            },
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              child: const Icon(
                Icons.copy_rounded,
                color: AppTheme.primaryGlow,
                size: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

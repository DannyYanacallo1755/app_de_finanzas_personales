import 'package:contador/domain/models/contact.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/core/motion/fade_slide_in.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/features/debts/views/contact_sheet.dart';
import 'package:contador/ui/features/debts/views/debt_style.dart';
import 'package:contador/ui/features/debts/views/loan_sheet.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Personas y entidades a las que les debes, con sus cuentas.
class ContactsScreen extends StatelessWidget {
  const ContactsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final contacts = provider.contacts;
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: const Text('Contactos')),
      floatingActionButton: FloatingActionButton(
        key: const Key('contacts-new'),
        tooltip: 'Nuevo contacto',
        onPressed: () => ContactSheet.show(context),
        child: const Icon(Icons.person_add_alt_1_rounded),
      ),
      body: contacts.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Aún no tienes contactos. Agrégalos aquí o al registrar '
                  'una deuda.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 100),
              itemCount: contacts.length,
              itemBuilder: (context, i) {
                final c = contacts[i];
                final owed = provider.openDebts
                    .where((d) => d.contactId == c.id)
                    .fold(0.0, (s, d) => s + d.remaining);
                return FadeSlideIn(
                  index: i,
                  child: ListTile(
                    key: Key('contact-${c.id}'),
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
                    subtitle: Text(
                      [
                        c.accounts.isEmpty
                            ? 'Sin cuentas'
                            : c.accounts.length == 1
                            ? c.accounts.single.bank
                            : '${c.accounts.length} cuentas',
                        if (owed > 0)
                          'le debes ${AppTheme.formatCurrency(owed)}',
                      ].join(' · '),
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    trailing: IconButton(
                      tooltip: 'Borrar contacto',
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppTheme.textSecondary,
                      ),
                      onPressed: () => _delete(context, c),
                    ),
                    onTap: () => ContactSheet.show(context, initial: c),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _delete(BuildContext context, Contact contact) async {
    final provider = context.read<AppProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        title: Text(
          '¿Borrar a ${contact.name}?',
          style: const TextStyle(color: AppTheme.textPrimary),
        ),
        content: const Text(
          'Sus deudas cerradas conservan su nombre.',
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
              'Borrar',
              style: TextStyle(color: AppTheme.danger),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await provider.deleteContact(contact);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(debtErrorText(e))));
    }
  }
}

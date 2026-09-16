import 'package:contador/domain/models/money_transfer.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/core/widgets/payment_method_style.dart';
import 'package:flutter/material.dart';

/// Mueve dinero entre banco y efectivo sin cambiar el total: un retiro en
/// el cajero o un depósito. Devuelve el movimiento o `null` si se canceló.
class MoveMoneySheet extends StatefulWidget {
  const MoveMoneySheet({
    super.key,
    required this.date,
    required this.cashRemaining,
    required this.bankRemaining,
  });

  final DateTime date;

  /// Lo que hay hoy en cada lado, para mostrar cómo quedan.
  final double cashRemaining;
  final double bankRemaining;

  static Future<MoneyTransfer?> show(
    BuildContext context, {
    required DateTime date,
    required double cashRemaining,
    required double bankRemaining,
  }) => showModalBottomSheet<MoneyTransfer>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => MoveMoneySheet(
      date: date,
      cashRemaining: cashRemaining,
      bankRemaining: bankRemaining,
    ),
  );

  @override
  State<MoveMoneySheet> createState() => _MoveMoneySheetState();
}

class _MoveMoneySheetState extends State<MoveMoneySheet> {
  final _amount = TextEditingController();
  bool _withdrawal = true;
  String? _error;

  PaymentMethod get _from =>
      _withdrawal ? PaymentMethod.bank : PaymentMethod.cash;
  PaymentMethod get _to =>
      _withdrawal ? PaymentMethod.cash : PaymentMethod.bank;

  double get _parsed => double.tryParse(_amount.text.replaceAll(',', '.')) ?? 0;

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

  void _save() {
    final amount = _parsed;
    if (amount <= 0) {
      setState(() => _error = 'Introduce un importe válido');
      return;
    }
    Navigator.pop(
      context,
      MoneyTransfer(amount: amount, from: _from, to: _to, date: widget.date),
    );
  }

  double _after(PaymentMethod method) {
    final current = method == PaymentMethod.cash
        ? widget.cashRemaining
        : widget.bankRemaining;
    if (method == _to) return current + _parsed;
    return current - _parsed;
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
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Mover dinero',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'El total no cambia; solo cambia de lugar.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _DirectionOption(
                  key: const Key('move-withdrawal'),
                  title: 'Retiro',
                  subtitle: 'Banco → Efectivo',
                  icon: Icons.local_atm_rounded,
                  selected: _withdrawal,
                  onTap: () => setState(() => _withdrawal = true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _DirectionOption(
                  key: const Key('move-deposit'),
                  title: 'Depósito',
                  subtitle: 'Efectivo → Banco',
                  icon: Icons.savings_rounded,
                  selected: !_withdrawal,
                  onTap: () => setState(() => _withdrawal = false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('move-amount'),
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
            decoration: InputDecoration(
              labelText: 'Monto',
              prefixText: r'$ ',
              errorText: _error,
            ),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 20),
          // Flujo: de dónde sale y a dónde llega, con cómo queda cada lado.
          Row(
            children: [
              Expanded(
                child: _SideAfter(method: _from, after: _after(_from)),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  color: AppTheme.textSecondary,
                  size: 20,
                ),
              ),
              Expanded(
                child: _SideAfter(method: _to, after: _after(_to)),
              ),
            ],
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            key: const Key('move-save'),
            onPressed: _save,
            child: Text(
              _withdrawal ? 'Registrar retiro' : 'Registrar depósito',
            ),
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

class _DirectionOption extends StatelessWidget {
  const _DirectionOption({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppTheme.primary : AppTheme.textSecondary;
    return Material(
      color: selected
          ? AppTheme.primary.withValues(alpha: 0.12)
          : AppTheme.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: selected ? AppTheme.primary : AppTheme.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(
                  color: selected ? AppTheme.textPrimary : color,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cómo queda un lado tras el movimiento.
class _SideAfter extends StatelessWidget {
  const _SideAfter({required this.method, required this.after});

  final PaymentMethod method;
  final double after;

  @override
  Widget build(BuildContext context) {
    final negative = after < 0;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: method.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(method.icon, color: method.color, size: 14),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${method.label} · quedará',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: method.color, fontSize: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '${negative ? '-' : ''}${AppTheme.formatCurrency(after.abs())}',
              style: TextStyle(
                color: negative ? AppTheme.danger : AppTheme.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

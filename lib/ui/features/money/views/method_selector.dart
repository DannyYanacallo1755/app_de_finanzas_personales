import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/core/widgets/payment_method_style.dart';
import 'package:flutter/material.dart';

/// Elige dónde entra o de dónde sale el dinero: efectivo, banco o, si
/// [allowNone], sin especificar.
class MethodSelector extends StatelessWidget {
  const MethodSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.allowNone = false,
    this.keyPrefix = 'method',
  });

  final PaymentMethod? value;
  final ValueChanged<PaymentMethod?> onChanged;
  final bool allowNone;

  /// Prefijo de las claves de cada opción (`<prefix>-cash`, `-bank`, `-none`).
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final method in PaymentMethod.values) ...[
          Expanded(
            child: _MethodOption(
              key: Key('$keyPrefix-${method.name}'),
              icon: method.icon,
              label: method.label,
              color: method.color,
              selected: value == method,
              onTap: () => onChanged(method),
            ),
          ),
          const SizedBox(width: 8),
        ],
        if (allowNone)
          Expanded(
            child: _MethodOption(
              key: Key('$keyPrefix-none'),
              icon: Icons.remove_rounded,
              label: 'Sin especificar',
              color: AppTheme.textSecondary,
              selected: value == null,
              onTap: () => onChanged(null),
            ),
          )
        else
          const SizedBox.shrink(),
      ],
    );
  }
}

class _MethodOption extends StatelessWidget {
  const _MethodOption({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? color.withValues(alpha: 0.15) : AppTheme.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? color.withValues(alpha: 0.6) : AppTheme.border,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: selected ? color : AppTheme.textSecondary,
                size: 18,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? color : AppTheme.textSecondary,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

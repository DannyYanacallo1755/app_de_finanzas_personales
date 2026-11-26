import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Título pequeño en mayúsculas que separa secciones dentro de una pantalla
/// u hoja (p. ej. "FECHA", "INGRESOS EXTRA").
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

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

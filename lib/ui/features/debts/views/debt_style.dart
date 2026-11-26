import 'package:contador/domain/models/contact.dart';
import 'package:contador/domain/models/debt.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Ícono de cada tipo de contacto.
extension ContactKindStyle on ContactKind {
  IconData get icon => switch (this) {
    ContactKind.person => Icons.person_rounded,
    ContactKind.bank => Icons.account_balance_rounded,
    ContactKind.card => Icons.credit_card_rounded,
  };
}

extension DebtKindStyle on DebtKind {
  IconData get icon => switch (this) {
    DebtKind.loan => Icons.south_west_rounded,
    DebtKind.owed => Icons.receipt_long_rounded,
  };
}

/// Fecha corta en español: "5 dic" o "5 dic 2027" si es de otro año.
String debtDate(DateTime d, {DateTime? today}) {
  final now = today ?? DateTime.now();
  return d.year == now.year
      ? AppTheme.formatShortDate(d)
      : AppTheme.formatDate(d);
}

/// Lee un monto escrito por el usuario ("12,50" o "12.50"); `null` si no es
/// un número mayor que 0.
double? parseAmount(String text) {
  final value = double.tryParse(text.trim().replaceAll(',', '.'));
  if (value == null || value.isNaN || value <= 0) return null;
  return value;
}

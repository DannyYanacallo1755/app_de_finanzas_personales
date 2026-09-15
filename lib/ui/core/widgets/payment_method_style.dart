import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Icono y color de cada método de pago en la interfaz.
extension PaymentMethodStyle on PaymentMethod {
  IconData get icon => switch (this) {
        PaymentMethod.cash => Icons.payments_rounded,
        PaymentMethod.bank => Icons.account_balance_rounded,
      };

  Color get color => switch (this) {
        PaymentMethod.cash => AppTheme.cash,
        PaymentMethod.bank => AppTheme.bank,
      };
}

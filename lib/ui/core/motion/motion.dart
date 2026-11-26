import 'package:flutter/widgets.dart';

/// Tiempos y curvas compartidos: toda la app se mueve con el mismo ritmo.
abstract final class Motion {
  /// Respuesta a un toque (rebote de botones).
  static const fast = Duration(milliseconds: 150);

  /// Cambios de estado y contenido (fundidos, montos).
  static const medium = Duration(milliseconds: 250);

  /// Entradas de pantallas, hojas y barras de progreso.
  static const slow = Duration(milliseconds: 400);

  /// Retraso entre elementos de una entrada escalonada.
  static const staggerStep = Duration(milliseconds: 50);

  /// Para lo que entra o se asienta.
  static const Curve enter = Curves.easeOutCubic;

  /// Para lo que sale.
  static const Curve exit = Curves.easeInCubic;

  /// Retraso del elemento [index] en una entrada escalonada (máx. 8 pasos,
  /// para que una lista larga no tarde en aparecer).
  static Duration stagger(int index) => staggerStep * index.clamp(0, 8);

  /// `true` si el usuario pidió reducir el movimiento (iOS: Accesibilidad).
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

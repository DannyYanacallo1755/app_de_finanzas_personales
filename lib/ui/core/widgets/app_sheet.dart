import 'package:contador/ui/core/motion/fade_slide_in.dart';
import 'package:contador/ui/core/motion/motion.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Abre una hoja inferior con el aspecto común de la app: fondo de tarjeta,
/// esquinas de 28, zona segura y altura según su contenido. Sube con una
/// curva suave y su contenido entra con un leve fundido.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    sheetAnimationStyle: Motion.reduced(context)
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: Motion.slow,
            reverseDuration: Motion.medium,
            curve: Motion.enter,
            reverseCurve: Motion.exit,
          ),
    builder: (sheetContext) =>
        FadeSlideIn(offset: 10, child: builder(sheetContext)),
  );
}

/// La barrita de arriba de las hojas que indica que se pueden arrastrar.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: AppTheme.border,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

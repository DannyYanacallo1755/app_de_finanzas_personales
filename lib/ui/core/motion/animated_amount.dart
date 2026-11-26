import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Un monto que "cuenta" desde su valor anterior hasta [value] cada vez que
/// cambia. Usa cifras tabulares para que el texto no baile al animar.
class AnimatedAmount extends StatelessWidget {
  const AnimatedAmount({
    super.key,
    required this.value,
    required this.format,
    this.style,
  });

  final double value;
  final String Function(double value) format;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final tabular = (style ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value),
      duration: Motion.reduced(context) ? Duration.zero : Motion.slow,
      curve: Motion.enter,
      builder: (context, v, _) => Text(
        format(v),
        style: tabular,
        semanticsLabel: format(value),
      ),
    );
  }
}

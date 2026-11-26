import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Envuelve algo tocable: se encoge un poco al presionarlo, vuelve al soltar
/// y da una vibración leve. Sin [onTap] no reacciona.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.scaleTo = 0.96,
    this.haptic = true,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Escala mientras se mantiene presionado.
  final double scaleTo;
  final bool haptic;

  /// Nombre para VoiceOver cuando el hijo no tiene texto propio.
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: Motion.fast,
  );
  late final Animation<double> _scale = Tween<double>(
    begin: 1,
    end: widget.scaleTo,
  ).chain(CurveTween(curve: Motion.enter)).animate(_ctrl);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.haptic) HapticFeedback.lightImpact();
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _ctrl.forward() : null,
        onTapUp: enabled ? (_) => _ctrl.reverse() : null,
        onTapCancel: enabled ? () => _ctrl.reverse() : null,
        onTap: enabled ? _handleTap : null,
        child: ScaleTransition(scale: _scale, child: widget.child),
      ),
    );
  }
}

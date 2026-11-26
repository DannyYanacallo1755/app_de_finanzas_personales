import 'dart:async';

import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Hace aparecer [child] con un fundido y un leve deslizamiento hacia arriba.
/// Con [index] se escalona respecto a sus hermanos (`Motion.stagger`).
/// Si el usuario reduce el movimiento, aparece de inmediato.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 16,
  });

  final Widget child;
  final int index;

  /// Distancia en px desde la que sube.
  final double offset;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: Motion.slow,
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _ctrl,
    curve: Motion.enter,
  );
  Timer? _delay;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.reduced(context)) {
      _ctrl.value = 1;
      return;
    }
    final delay = Motion.stagger(widget.index);
    if (delay == Duration.zero) {
      _ctrl.forward();
    } else {
      _delay = Timer(delay, () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(
          offset: Offset(0, widget.offset * (1 - _t.value)),
          child: child,
        ),
      ),
    );
  }
}

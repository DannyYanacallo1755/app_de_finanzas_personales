import 'package:contador/ui/core/motion/animated_amount.dart';
import 'package:contador/ui/core/motion/animated_progress_bar.dart';
import 'package:contador/ui/core/motion/fade_slide_in.dart';
import 'package:contador/ui/core/motion/pressable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {bool disableAnimations = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: disableAnimations),
  child: MaterialApp(home: Scaffold(body: Center(child: child))),
);

void main() {
  testWidgets('FadeSlideIn shows child immediately when animations are off', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const FadeSlideIn(index: 3, child: Text('hola')),
        disableAnimations: true,
      ),
    );
    final opacity = tester.widget<Opacity>(
      find.ancestor(of: find.text('hola'), matching: find.byType(Opacity)),
    );
    expect(opacity.opacity, 1);
  });

  testWidgets('FadeSlideIn ends fully visible', (tester) async {
    await tester.pumpWidget(
      _wrap(const FadeSlideIn(index: 2, child: Text('hola'))),
    );
    await tester.pumpAndSettle();
    final opacity = tester.widget<Opacity>(
      find.ancestor(of: find.text('hola'), matching: find.byType(Opacity)),
    );
    expect(opacity.opacity, 1);
  });

  testWidgets('AnimatedAmount counts to the new value', (tester) async {
    String format(double v) => v.toStringAsFixed(0);
    await tester.pumpWidget(
      _wrap(AnimatedAmount(value: 100, format: format)),
    );
    await tester.pumpAndSettle();
    expect(find.text('100'), findsOneWidget);

    await tester.pumpWidget(
      _wrap(AnimatedAmount(value: 300, format: format)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('300'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('300'), findsOneWidget);
  });

  testWidgets('AnimatedProgressBar clamps its value', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const SizedBox(
          width: 200,
          child: AnimatedProgressBar(value: 1.7, color: Colors.red),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final box = tester.widget<FractionallySizedBox>(
      find.byType(FractionallySizedBox),
    );
    expect(box.widthFactor, 1);
  });

  testWidgets('Pressable calls onTap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        Pressable(
          haptic: false,
          onTap: () => taps++,
          child: const Text('tócame'),
        ),
      ),
    );
    await tester.tap(find.text('tócame'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('Pressable without onTap is not tappable', (tester) async {
    await tester.pumpWidget(
      _wrap(const Pressable(onTap: null, child: Text('quieto'))),
    );
    await tester.tap(find.text('quieto'));
    await tester.pumpAndSettle();
    expect(find.text('quieto'), findsOneWidget);
  });
}

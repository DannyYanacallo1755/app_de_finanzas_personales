import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Wraps the whole app so the keyboard can always be dismissed:
/// - tapping anywhere outside a text field hides it (all platforms);
/// - on iOS, a "Listo" toolbar is shown on top of the keyboard, because the
///   numeric keyboard has no return/done key of its own.
///
/// The toolbar height is added to [MediaQueryData.viewInsets], so screens and
/// bottom sheets lay out above the toolbar instead of being covered by it.
class KeyboardDismissWrapper extends StatelessWidget {
  const KeyboardDismissWrapper({super.key, required this.child});

  final Widget child;

  static const double _toolbarHeight = 44;

  static void _hideKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final keyboardHeight = mq.viewInsets.bottom;
    final showToolbar =
        defaultTargetPlatform == TargetPlatform.iOS && keyboardHeight > 0;

    final content = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _hideKeyboard,
      child: child,
    );

    return Stack(
      children: [
        MediaQuery(
          data: mq.copyWith(
            viewInsets: mq.viewInsets.copyWith(
              bottom: keyboardHeight + (showToolbar ? _toolbarHeight : 0),
            ),
          ),
          child: content,
        ),
        // The content above never changes position in the tree; only the
        // toolbar is toggled, so the app is not rebuilt and keeps its focus.
        if (showToolbar)
          Positioned(
            left: 0,
            right: 0,
            bottom: keyboardHeight,
            height: _toolbarHeight,
            child: Material(
              color: AppTheme.cardBg,
              child: Container(
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppTheme.border)),
                ),
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: TextButton.icon(
                  onPressed: _hideKeyboard,
                  icon: const Icon(Icons.keyboard_hide_rounded, size: 20),
                  label: const Text(
                    'Listo',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.primaryGlow,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

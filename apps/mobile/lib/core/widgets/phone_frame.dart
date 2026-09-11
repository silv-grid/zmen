import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Constrains the app to a phone-width column on wide viewports.
///
/// ZMEN is a phone app. Run on the web — which is how it gets demoed before
/// an APK exists — an unconstrained layout stretches buttons to 1500px and
/// blows the reminder grid up to full-screen cards, because every width in
/// the design is relative. Capping the width keeps the web build an honest
/// preview of the phone build rather than a different, broken layout.
///
/// Applied through `MaterialApp.builder`, so it wraps pushed routes and
/// dialogs too, not just the first screen.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});

  final Widget child;

  /// The design's reference frame is 393pt wide (`Size (px) 393 x 852` in
  /// FlutterFlow). A little slack keeps larger phones from being letterboxed.
  static const maxWidth = 480.0;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width <= maxWidth) return child;

    return ColoredBox(
      // A neutral gutter, so the app's own white surface still reads as the
      // page rather than dissolving into the background.
      color: AppColors.background,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxWidth),
          child: ClipRect(child: child),
        ),
      ),
    );
  }
}

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Constrains the app to a phone-width column on a wide **web** viewport.
///
/// ZMEN is a phone app. Run in a desktop browser — which is how it gets
/// demoed before an APK exists — an unconstrained layout stretches buttons to
/// 1500px and blows the reminder grid up to full-screen cards, because every
/// width in the design is relative. Capping the width keeps the web build an
/// honest preview of the phone build.
///
/// Deliberately web-only. On a device this must never engage: a phone in
/// landscape (852x393 logical) and every tablet are over the cap, and
/// letterboxing those would be a bug, not a preview.
///
/// Applied through `MaterialApp.builder`, so it wraps pushed routes and
/// dialogs too, not just the first screen.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child, bool? enabled})
    : enabled = enabled ?? kIsWeb;

  final Widget child;

  /// Defaults to [kIsWeb]. Overridable so the behaviour can be tested off the
  /// web, where `kIsWeb` is always false.
  final bool enabled;

  /// The design's reference frame is 393pt wide (`Size (px) 393 x 852` in
  /// FlutterFlow). A little slack keeps larger phones from being letterboxed.
  static const maxWidth = 480.0;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;

    final media = MediaQuery.of(context);
    if (media.size.width <= maxWidth) return child;

    return ColoredBox(
      // A neutral gutter, so the app's own white surface still reads as the
      // page rather than dissolving into the background.
      color: AppColors.background,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxWidth),
          child: MediaQuery(
            // Without this the app inside the column still reads the full
            // window width, so anything measuring MediaQuery — and the
            // horizontal safe-area insets — would describe space the app does
            // not actually occupy.
            data: media.copyWith(
              size: Size(maxWidth, media.size.height),
              padding: media.padding.copyWith(left: 0, right: 0),
              viewPadding: media.viewPadding.copyWith(left: 0, right: 0),
            ),
            child: ClipRect(child: child),
          ),
        ),
      ),
    );
  }
}

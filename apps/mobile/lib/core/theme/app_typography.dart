import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Type scale translated from the Tailwind classes in
/// `src/constants/typography.js`. Tailwind sizes map as:
/// text-3xl -> 30, text-2xl -> 24, text-xl -> 20, text-base -> 16, text-sm -> 14.
abstract final class AppTypography {
  /// Pinned rather than left to the platform default.
  ///
  /// The FlutterFlow design was drawn against Roboto, and an unpinned family
  /// resolves to San Francisco on iOS and to whatever the browser offers on
  /// web — different metrics, so the spacing tuned here would not hold. Roboto
  /// ships with Android and with Flutter's web renderer; elsewhere the system
  /// font is a reasonable fallback.
  static const family = 'Roboto';

  /// Roboto carries no emoji glyphs, so an emoji styled with the app's family
  /// alone falls through to tofu. Naming the platform emoji faces as fallbacks
  /// keeps the design's emoji rendering on device and in test renders alike.
  static const emojiFallback = <String>[
    'Segoe UI Emoji',
    'Apple Color Emoji',
    'Noto Color Emoji',
  ];

  /// Decorative emoji used by the design (the greeting wave, the verdict).
  static TextStyle emoji(double size) =>
      TextStyle(fontSize: size, fontFamilyFallback: emojiFallback);

  static const display = TextStyle(
    fontFamily: family,
    fontSize: 30,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    color: AppColors.text,
  );

  static const heading = TextStyle(
    fontFamily: family,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    color: AppColors.text,
  );

  static const subheading = TextStyle(
    fontFamily: family,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: AppColors.text,
  );

  static const body = TextStyle(
    fontFamily: family,
    fontSize: 16,
    height: 1.5,
    color: AppColors.text,
  );

  static const caption = TextStyle(
    fontFamily: family,
    fontSize: 14,
    height: 1.43,
    color: AppColors.textSecondary,
  );

  static const button = TextStyle(
    fontFamily: family,
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );
}

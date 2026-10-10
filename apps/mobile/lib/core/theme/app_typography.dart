import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Type scale from `docs/DESIGN.md` §1.2 (sizes and weights are est.).
///
/// Headings use Plus Jakarta Sans and body text uses Inter. The font files are
/// not bundled yet (waiting on the Lead, ELE-21), so [fallback] keeps the
/// system font in use until the `fonts:` section is added to `pubspec.yaml`.
abstract final class AppTypography {
  static const headingFamily = 'PlusJakartaSans';
  static const bodyFamily = 'Inter';

  /// Used until the font assets exist. Roboto ships with Android.
  static const fallback = <String>['Roboto'];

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

  /// Home "4" (Last Check).
  static const display = TextStyle(
    fontFamily: headingFamily,
    fontFamilyFallback: fallback,
    fontSize: 64,
    fontWeight: FontWeight.w800,
    color: AppColors.onSurface,
  );

  /// "Before You Begin", "Direct Clinical Consultation".
  static const heading = TextStyle(
    fontFamily: headingFamily,
    fontFamilyFallback: fallback,
    fontSize: 26,
    fontWeight: FontWeight.w700,
    color: AppColors.onSurface,
  );

  /// "Normal Screening Result", "Privacy Policy & Terms of Service".
  static const headingMedium = TextStyle(
    fontFamily: headingFamily,
    fontFamilyFallback: fallback,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    color: AppColors.onSurface,
  );

  /// App bar title.
  static const subheading = TextStyle(
    fontFamily: headingFamily,
    fontFamilyFallback: fallback,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: AppColors.onSurface,
  );

  /// Card title: hospital name, reminder titles.
  static const titleSmall = TextStyle(
    fontFamily: headingFamily,
    fontFamilyFallback: fallback,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.onSurface,
  );

  static const body = TextStyle(
    fontFamily: bodyFamily,
    fontFamilyFallback: fallback,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: AppColors.onSurface,
  );

  /// Buttons and chips.
  static const button = TextStyle(
    fontFamily: bodyFamily,
    fontFamilyFallback: fallback,
    fontSize: 14,
    fontWeight: FontWeight.w600,
  );

  /// Distances, helper text, disclaimers.
  static const caption = TextStyle(
    fontFamily: bodyFamily,
    fontFamilyFallback: fallback,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: AppColors.onSurfaceVariant,
  );

  /// "CARE & SERVICES", "ON-DEMAND CARE". Pass uppercase text.
  static const overline = TextStyle(
    fontFamily: bodyFamily,
    fontFamilyFallback: fallback,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.5,
    color: AppColors.onSurfaceVariant,
  );

  /// "7.4", "42" on Reports.
  static const metric = TextStyle(
    fontFamily: headingFamily,
    fontFamilyFallback: fallback,
    fontSize: 40,
    fontWeight: FontWeight.w700,
    color: AppColors.onSurface,
  );

  static const textTheme = TextTheme(
    displayLarge: display,
    headlineLarge: heading,
    headlineMedium: headingMedium,
    titleLarge: subheading,
    titleMedium: titleSmall,
    bodyLarge: body,
    bodyMedium: body,
    bodySmall: caption,
    labelLarge: button,
    labelMedium: button,
    labelSmall: overline,
  );
}

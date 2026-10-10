import 'package:flutter/material.dart';

/// Palette sampled from the design PNGs (`docs/DESIGN.md` §1.1).
///
/// Widgets should read colours from `Theme.of(context).colorScheme` and
/// `context.zmen` ([ZmenColors]) rather than from here. These constants exist
/// so the theme can be built, and so code that cannot see a `BuildContext`
/// (data models) has something to point at.
abstract final class AppColors {
  // Material 3 roles.
  static const primary = Color(0xFF005E55);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryContainer = Color(0xFF9AF3E3);
  static const onPrimaryContainer = Color(0xFF005048);

  static const surface = Color(0xFFF9F9FF);
  static const surfaceContainerLowest = Color(0xFFFFFFFF);
  static const surfaceContainerLow = Color(0xFFF0F3FF);
  static const surfaceContainer = Color(0xFFE7EEFF);
  static const surfaceContainerHigh = Color(0xFFDEE8FF);
  static const surfaceContainerHighest = Color(0xFFD8E3FB);
  static const onSurface = Color(0xFF111C2D);
  static const onSurfaceVariant = Color(0xFF3E4947);

  static const error = Color(0xFFBA1A1A);
  static const errorContainer = Color(0xFFFFDAD6);
  static const onErrorContainer = Color(0xFF93000A);

  static const tertiary = Color(0xFF804400);
  static const tertiaryContainer = Color(0xFFFFDCC3);

  static const secondary = Color(0xFF3B4CD1);
  static const secondaryContainer = Color(0xFFEFF0FF);

  // Custom tokens (exposed to widgets through ZmenColors).
  static const primaryAction = Color(0xFF0E796D);
  static const primarySoft = Color(0xFFE6EFEE);
  static const navInactive = Color(0xFF586965);
  static const errorSoft = Color(0xFFFBECEF);
  static const tertiaryContainerSoft = Color(0xFFFFEADB); // est.
  static const chartPh = Color(0xFF5B55DB);
  static const chartOutlier = Color(0xFFC25E25);
  static const statusOk = Color(0xFF059669);
  static const statusOkContainer = Color(0xFFECFDF5);
  static const online = Color(0xFF10B981);
  static const calendarPast = Color(0xFFFE4949);

  // Legacy names, re-pointed at the new palette so screens that have not been
  // rebuilt yet keep compiling and pick up the new colours. Remove as the
  // screen issues migrate to the theme.
  static const white = surfaceContainerLowest;
  static const background = surface;
  static const text = onSurface;
  static const textSecondary = onSurfaceVariant;

  /// Borders, dividers and disabled fills only.
  static const muted = surfaceContainerHighest;
  static const secondaryOnLight = secondary;
  static const dangerOnLight = error;
  static const successOnLight = onPrimaryContainer;
  static const warningOnLight = tertiary;

  /// Risk tier colours for the classifier's binary output
  /// (see `docs/SCORING.md` §3). Used by `lib/data/models/risk_level.dart`.
  static const riskLow = successOnLight;
  static const riskHigh = dangerOnLight;
  static const riskUnknown = textSecondary;
}

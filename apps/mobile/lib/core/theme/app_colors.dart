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

  // Legacy names, re-pointed at the new palette so code that has not migrated
  // keeps compiling. Removing them is a separate issue.
  @Deprecated('Use ZmenColors')
  static const white = surfaceContainerLowest;
  @Deprecated('Use ZmenColors')
  static const background = surface;
  @Deprecated('Use ZmenColors')
  static const text = onSurface;
  @Deprecated('Use ZmenColors')
  static const textSecondary = onSurfaceVariant;

  /// Borders, dividers and disabled fills only.
  @Deprecated('Use ZmenColors')
  static const muted = surfaceContainerHighest;
  @Deprecated('Use ZmenColors')
  static const secondaryOnLight = secondary;
  @Deprecated('Use ZmenColors')
  static const dangerOnLight = error;
  @Deprecated('Use ZmenColors')
  static const successOnLight = onPrimaryContainer;
  @Deprecated('Use ZmenColors')
  static const warningOnLight = tertiary;

  /// Risk tier colours for the classifier's binary output
  /// (see `docs/SCORING.md` §3). Mapped to `RiskLevel` in
  /// `risk_level_colors.dart`.
  static const riskLow = onPrimaryContainer;
  static const riskHigh = error;
  static const riskUnknown = onSurfaceVariant;
}

import 'package:flutter/material.dart';

/// Brand palette carried over from the legacy React Native tokens
/// (`legacy/mobile-react-native/src/constants/colors.js`) and the FlutterFlow
/// design.
///
/// Two families live here on purpose:
///
/// * **Surface colours** ([primary], [secondary], [success], [warning],
///   [danger]) are the brand hues. They are correct as fills, borders, and
///   icon tints, where WCAG's 4.5:1 text rule does not apply.
/// * **`*OnLight` colours** are the darkened counterparts for *text* on a
///   white or [background] surface. The raw brand hues fail contrast badly as
///   small text — `secondary` lands at 2.8:1 and `muted` at 1.7:1 — so text
///   must use these instead. Ratios below are against white.
abstract final class AppColors {
  static const primary = Color(0xFF080890); // 14.5:1 — safe as text
  static const secondary = Color(0xFF8F8FF0);
  static const background = Color(0xFFF7F7FC);
  static const text = Color(0xFF040404); // 20.1:1

  /// Borders, dividers, and disabled fills only — never text.
  static const muted = Color(0xFFC4C4D0);

  static const white = Color(0xFFFFFFFF);
  static const success = Color(0xFF0F9D58);
  static const warning = Color(0xFFF4B400);
  static const danger = Color(0xFFDB4437);

  /// Secondary body copy, captions, and helper text. 6.7:1.
  static const textSecondary = Color(0xFF5A5A6E);

  /// The periwinkle accent, darkened for use as text (phase labels, links).
  /// 5.4:1.
  static const secondaryOnLight = Color(0xFF5B5BD6);

  /// 5.6:1 — error text and destructive labels.
  static const dangerOnLight = Color(0xFFC62828);

  /// 5.4:1 — "Normal" verdicts and passing metrics.
  static const successOnLight = Color(0xFF0B7A43);

  /// 5.5:1 — cautions and debug notices.
  static const warningOnLight = Color(0xFF8A6100);

  /// Risk tier colours for the classifier's binary output
  /// (see `docs/SCORING.md` §3). Text-safe variants.
  static const riskLow = successOnLight;
  static const riskHigh = dangerOnLight;
  static const riskUnknown = textSecondary;
}

import 'package:flutter/material.dart';

/// Design tokens ported 1:1 from the legacy React Native app
/// (`legacy/mobile-react-native/src/constants/colors.js`).
abstract final class AppColors {
  static const primary = Color(0xFF080890);
  static const secondary = Color(0xFF8F8FF0);
  static const background = Color(0xFFF7F7FC);
  static const muted = Color(0xFFC4C4D0);
  static const text = Color(0xFF040404);
  static const white = Color(0xFFFFFFFF);
  static const success = Color(0xFF0F9D58);
  static const warning = Color(0xFFF4B400);
  static const danger = Color(0xFFDB4437);

  /// Risk tier colors. The tiers themselves are defined in
  /// `docs/SCORING.md` and must stay in sync with the AI server.
  static const riskLow = success;
  static const riskMild = Color(0xFF7CB342);
  static const riskMedium = warning;
  static const riskModerate = Color(0xFFEF6C00);
  static const riskHigh = danger;
  static const riskUnknown = muted;
}

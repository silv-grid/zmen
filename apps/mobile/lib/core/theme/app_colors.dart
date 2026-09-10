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

  /// Risk tier colors for the PRO classifier's binary output
  /// (see `docs/SCORING.md` §3).
  static const riskLow = success;
  static const riskHigh = danger;
  static const riskUnknown = muted;
}

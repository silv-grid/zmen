import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Type scale translated from the Tailwind classes in
/// `src/constants/typography.js`. Tailwind sizes map as:
/// text-3xl -> 30, text-2xl -> 24, text-xl -> 20, text-base -> 16, text-sm -> 14.
abstract final class AppTypography {
  static const display = TextStyle(
    fontSize: 30,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    color: AppColors.text,
  );

  static const heading = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    color: AppColors.text,
  );

  static const subheading = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: AppColors.text,
  );

  static const body = TextStyle(
    fontSize: 16,
    height: 1.5,
    color: AppColors.text,
  );

  static const caption = TextStyle(
    fontSize: 14,
    height: 1.43,
    color: AppColors.textSecondary,
  );

  static const button = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
}

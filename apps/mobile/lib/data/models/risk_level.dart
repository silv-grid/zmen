import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Risk tiers. URO form scoring uses Low/Medium/High; URO strip scoring uses a
/// four-tier Low/Mild/Moderate/High scale. Both are represented here so a single
/// widget can render either. See `docs/SCORING.md`.
enum RiskLevel {
  low('Low'),
  mild('Mild'),
  medium('Medium'),
  moderate('Moderate'),
  high('High'),
  unknown('Unknown');

  const RiskLevel(this.label);

  final String label;

  static RiskLevel fromString(String? value) => switch (value?.toLowerCase()) {
    'low' => RiskLevel.low,
    'mild' => RiskLevel.mild,
    'medium' => RiskLevel.medium,
    'moderate' => RiskLevel.moderate,
    'high' => RiskLevel.high,
    _ => RiskLevel.unknown,
  };

  Color get color => switch (this) {
    RiskLevel.low => AppColors.riskLow,
    RiskLevel.mild => AppColors.riskMild,
    RiskLevel.medium => AppColors.riskMedium,
    RiskLevel.moderate => AppColors.riskModerate,
    RiskLevel.high => AppColors.riskHigh,
    RiskLevel.unknown => AppColors.riskUnknown,
  };

  /// True when the tier warrants surfacing a "consult a clinician" prompt.
  bool get needsFollowUp =>
      this == RiskLevel.moderate || this == RiskLevel.high;
}

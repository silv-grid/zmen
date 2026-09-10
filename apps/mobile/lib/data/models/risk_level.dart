import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// PRO's classifier is a binary Normal/BPH model with no probability output,
/// so risk is binary too — there is no Medium tier to threshold into
/// (docs/SCORING.md §3). `unknown` covers an unparseable or missing result.
enum RiskLevel {
  low('Low'),
  high('High'),
  unknown('Unknown');

  const RiskLevel(this.label);

  final String label;

  Color get color => switch (this) {
    RiskLevel.low => AppColors.riskLow,
    RiskLevel.high => AppColors.riskHigh,
    RiskLevel.unknown => AppColors.riskUnknown,
  };
}

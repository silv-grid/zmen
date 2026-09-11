import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// The classifier is a binary Normal/BPH model with no probability output, so
/// risk is binary too — there is no Medium tier to threshold into
/// (docs/SCORING.md §3). [unknown] covers a missing or unparseable result.
enum RiskLevel {
  low('Low'),
  high('High'),
  unknown('Unknown');

  const RiskLevel(this.label);

  final String label;

  /// Maps the AI server's `classification_result` onto a tier. Keeping this
  /// in one place stops `== 'Normal'` comparisons spreading through the UI.
  factory RiskLevel.fromClassification(String? classification) =>
      switch (classification) {
        'Normal' => RiskLevel.low,
        'BPH' => RiskLevel.high,
        _ => RiskLevel.unknown,
      };

  /// Stored on history entries as `resultBadge`.
  String get badge => name;

  static RiskLevel fromBadge(String? badge) => switch (badge) {
    'low' => RiskLevel.low,
    'high' => RiskLevel.high,
    _ => RiskLevel.unknown,
  };

  Color get color => switch (this) {
    RiskLevel.low => AppColors.riskLow,
    RiskLevel.high => AppColors.riskHigh,
    RiskLevel.unknown => AppColors.riskUnknown,
  };
}

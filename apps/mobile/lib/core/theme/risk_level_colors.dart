import 'package:flutter/material.dart';

import '../../data/models/risk_level.dart';
import 'app_colors.dart';

/// Presentation colour for each [RiskLevel] tier, kept out of the data model.
extension RiskLevelColors on RiskLevel {
  Color get riskColor => switch (this) {
    RiskLevel.low => AppColors.riskLow,
    RiskLevel.high => AppColors.riskHigh,
    RiskLevel.unknown => AppColors.riskUnknown,
  };
}

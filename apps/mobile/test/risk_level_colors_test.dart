import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/risk_level_colors.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/risk_level.dart';

void main() {
  test('riskColor maps each tier to its AppColors risk colour', () {
    expect(RiskLevel.low.riskColor, AppColors.riskLow);
    expect(RiskLevel.high.riskColor, AppColors.riskHigh);
    expect(RiskLevel.unknown.riskColor, AppColors.riskUnknown);
  });
}

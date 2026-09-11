import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/models/risk_level.dart';

void main() {
  group('RiskLevel', () {
    test('has no Medium tier — the classifier is binary', () {
      expect(RiskLevel.values, [
        RiskLevel.low,
        RiskLevel.high,
        RiskLevel.unknown,
      ]);
    });

    test('maps the AI server classifications onto tiers', () {
      expect(RiskLevel.fromClassification('Normal'), RiskLevel.low);
      expect(RiskLevel.fromClassification('BPH'), RiskLevel.high);
    });

    test('an unexpected or missing classification is unknown, not low', () {
      // Defaulting to "low" would quietly present a failed prediction as a
      // clean result, which is the dangerous direction to be wrong in.
      expect(RiskLevel.fromClassification(null), RiskLevel.unknown);
      expect(RiskLevel.fromClassification(''), RiskLevel.unknown);
      expect(RiskLevel.fromClassification('normal'), RiskLevel.unknown);
    });

    test('badges round-trip through Firestore storage', () {
      for (final level in RiskLevel.values) {
        expect(RiskLevel.fromBadge(level.badge), level);
      }
    });

    test('an unrecognised stored badge degrades to unknown', () {
      expect(RiskLevel.fromBadge('medium'), RiskLevel.unknown);
      expect(RiskLevel.fromBadge(null), RiskLevel.unknown);
    });
  });
}

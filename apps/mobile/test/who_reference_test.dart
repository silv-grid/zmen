import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/models/risk_level.dart';
import 'package:zmen_mobile/features/test/domain/who_reference.dart';

void main() {
  group('WhoReference.buildMetrics', () {
    test('flags a normal sample as normal on both metrics', () {
      final metrics = WhoReference.buildMetrics(
        spermConcentration: 60,
        phLevel: 7.4,
      );

      expect(metrics, hasLength(2));
      expect(metrics.every((m) => m.isNormal), isTrue);
    });

    test('flags low concentration as abnormal at the WHO 2021 boundary', () {
      final metrics = WhoReference.buildMetrics(
        spermConcentration: 15.9,
        phLevel: 7.4,
      );

      final concentration = metrics.firstWhere(
        (m) => m.parameter == 'Sperm Concentration',
      );
      expect(concentration.isNormal, isFalse);
    });

    test('flags low pH as abnormal at the WHO 2021 boundary', () {
      final metrics = WhoReference.buildMetrics(
        spermConcentration: 60,
        phLevel: 7.1,
      );

      final ph = metrics.firstWhere((m) => m.parameter == 'pH Level');
      expect(ph.isNormal, isFalse);
    });
  });

  group('RiskLevel', () {
    test('has no Medium tier — the classifier is binary', () {
      expect(RiskLevel.values, [RiskLevel.low, RiskLevel.high, RiskLevel.unknown]);
    });
  });
}

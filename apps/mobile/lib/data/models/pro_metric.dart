import 'risk_level.dart';

/// One WHO-referenced metric shown on the PRO results screen.
/// Schema matches `docs/legacy-backend-core-spec.md` section 5.4, minus the
/// fields that depended on the never-built backend persistence layer.
class ProMetric {
  const ProMetric({
    required this.parameter,
    required this.value,
    required this.unit,
    required this.isNormal,
    required this.reference,
  });

  final String parameter;
  final double value;
  final String unit;
  final bool isNormal;
  final String reference;

  String get status => isNormal ? 'Normal' : 'Abnormal';
}

class ProAssessmentResult {
  const ProAssessmentResult({
    required this.classificationResult,
    required this.metrics,
    required this.phLevel,
    required this.spermConcentration,
    required this.viscosity,
  });

  final String classificationResult;
  final List<ProMetric> metrics;
  final double phLevel;
  final double spermConcentration;
  final double viscosity;

  List<String> get abnormalParameters =>
      [for (final m in metrics) if (!m.isNormal) m.parameter];

  /// Classifier is binary with no probability output, so risk is binary too:
  /// there is no Medium tier here (docs/SCORING.md §3).
  RiskLevel get riskLevel => classificationResult == 'Normal'
      ? RiskLevel.low
      : RiskLevel.high;
}

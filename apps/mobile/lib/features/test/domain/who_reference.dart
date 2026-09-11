import '../../../data/models/pro_metric.dart';

/// WHO 2021 reference ranges, from `docs/legacy-backend-core-spec.md` §12.4
/// and `docs/SCORING.md` §3. These are the only two numbers in the PRO flow
/// with a citable source.
abstract final class WhoReference {
  static const _spermConcentrationMin = 16.0; // Million/mL
  static const _phMin = 7.2;

  static List<ProMetric> buildMetrics({
    required double spermConcentration,
    required double phLevel,
  }) => [
    ProMetric(
      parameter: 'Sperm Concentration',
      value: spermConcentration,
      unit: 'Million/mL',
      isNormal: spermConcentration >= _spermConcentrationMin,
      reference: '>= $_spermConcentrationMin Million/mL (WHO 2021)',
    ),
    ProMetric(
      parameter: 'pH Level',
      value: phLevel,
      unit: '',
      isNormal: phLevel >= _phMin,
      reference: '>= $_phMin (WHO 2021)',
    ),
  ];
}

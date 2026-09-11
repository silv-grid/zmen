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

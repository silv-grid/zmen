import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/pro_metric.dart';
import '../../../data/repositories/pro_assessment_repository.dart';
import '../domain/pro_reference.dart';

/// Final PRO screen: classification plus WHO-referenced per-metric status.
/// Ported from `ProResultsScreen.js`, now driven by real model output
/// instead of `analyzeProResult()`'s invented arithmetic, and persisted to
/// Firestore on arrival (docs/FIRESTORE_SCHEMA.md).
class ProResultsScreen extends StatefulWidget {
  const ProResultsScreen({
    super.key,
    required this.classificationResult,
    required this.phLevel,
    required this.spermConcentration,
    required this.viscosity,
  });

  final String classificationResult;
  final double phLevel;
  final double spermConcentration;
  final double viscosity;

  @override
  State<ProResultsScreen> createState() => _ProResultsScreenState();
}

class _ProResultsScreenState extends State<ProResultsScreen> {
  final _repo = ProAssessmentRepository();
  late final ProAssessmentResult _result;

  bool _saving = true;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _result = ProAssessmentResult(
      classificationResult: widget.classificationResult,
      metrics: ProReference.buildMetrics(
        spermConcentration: widget.spermConcentration,
        phLevel: widget.phLevel,
      ),
      phLevel: widget.phLevel,
      spermConcentration: widget.spermConcentration,
      viscosity: widget.viscosity,
    );
    _save();
  }

  Future<void> _save() async {
    try {
      await _repo.save(
        classificationResult: _result.classificationResult,
        phLevel: _result.phLevel,
        spermConcentration: _result.spermConcentration,
        viscosity: _result.viscosity,
        abnormalCount: _result.abnormalParameters.length,
        abnormalParameters: _result.abnormalParameters,
      );
    } catch (e) {
      if (mounted) setState(() => _saveError = 'Could not save to History: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ZMEN PRO')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(
              title: 'PRO Results',
              subtitle: 'Semen analysis risk classification',
            ),
            ResultCard(
              title: 'Reproductive Risk Classification',
              scoreLabel: _result.classificationResult,
              risk: _result.riskLevel,
              summary:
                  'Screening support only. Not a diagnosis. Confirm with '
                  'clinical evaluation.',
              primaryActionLabel: 'Back to Home',
              onPrimaryAction: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
            ),
            if (_saving) ...[
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text('Saving to History…', style: AppTypography.caption),
                ],
              ),
            ],
            if (_saveError != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _saveError!,
                style: AppTypography.caption.copyWith(color: AppColors.danger),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Text('Metric breakdown', style: AppTypography.subheading),
            const SizedBox(height: AppSpacing.sm),
            for (final metric in _result.metrics) _MetricRow(metric: metric),
          ],
        ),
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.metric});

  final ProMetric metric;

  @override
  Widget build(BuildContext context) {
    final color = metric.isNormal ? AppColors.success : AppColors.danger;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    metric.parameter,
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    'Reference: ${metric.reference}',
                    style: AppTypography.caption,
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${metric.value.toStringAsFixed(1)} ${metric.unit}'.trim(),
                  style: AppTypography.body,
                ),
                Text(
                  metric.status,
                  style: AppTypography.caption.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

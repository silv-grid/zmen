import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/pro_metric.dart';
import '../domain/pro_reference.dart';

/// Final PRO screen: classification plus WHO-referenced per-metric status.
/// Ported from `ProResultsScreen.js`, now driven by real model output
/// instead of `analyzeProResult()`'s invented arithmetic.
class ProResultsScreen extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final result = ProAssessmentResult(
      classificationResult: classificationResult,
      metrics: ProReference.buildMetrics(
        spermConcentration: spermConcentration,
        phLevel: phLevel,
      ),
      phLevel: phLevel,
      spermConcentration: spermConcentration,
      viscosity: viscosity,
    );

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
              scoreLabel: result.classificationResult,
              risk: result.riskLevel,
              summary:
                  'Screening support only. Not a diagnosis. Confirm with '
                  'clinical evaluation.',
              primaryActionLabel: 'Retake PRO Flow',
              onPrimaryAction: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Metric breakdown', style: AppTypography.subheading),
            const SizedBox(height: AppSpacing.sm),
            for (final metric in result.metrics) _MetricRow(metric: metric),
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

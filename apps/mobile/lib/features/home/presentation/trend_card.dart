import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/history_entry.dart';

/// `docs/SCORING.md` §3 (WHO 2021). The same two numbers live privately in
/// `WhoReference`; they are repeated here because that file is in the domain
/// layer, which Frontend does not edit.
const double phMinimum = 7.2;
const double concentrationMinimum = 16;

/// One metric card: coloured dot and title, latest value with its status
/// pill, the WHO reference legend, then the trend chart.
class TrendCard extends StatelessWidget {
  const TrendCard({
    super.key,
    required this.title,
    required this.color,
    required this.latest,
    required this.pill,
    required this.legend,
    required this.chart,
  });

  /// pH Level Trend, built from [entries] (oldest first).
  factory TrendCard.ph(BuildContext context, List<HistoryEntry> entries) {
    final values = [for (final e in entries) e.phLevel!];
    final color = context.zmen.chartPh;
    final isLow = values.last < phMinimum;
    return TrendCard(
      title: 'pH Level Trend',
      color: color,
      latest: values.last.toStringAsFixed(1),
      pill: StatusPill(
        size: StatusPillSize.compact,
        kind: isLow ? StatusKind.bphFlagged : StatusKind.normal,
        label: isLow ? 'Low' : 'Normal',
      ),
      legend: 'WHO Lower Reference: ≥ $phMinimum',
      chart: TrendChart(
        height: 130,
        lineColor: color,
        referenceLow: phMinimum,
        referenceIsMinimum: true,
        semanticLabel: 'pH level trend, latest ${values.last}',
        points: [
          for (var i = 0; i < entries.length; i++)
            TrendPoint(
              value: values[i],
              label: _phLabel(entries, i, values[i]),
            ),
        ],
      ),
    );
  }

  /// Sperm Concentration, built from [entries] (oldest first).
  factory TrendCard.concentration(
    BuildContext context,
    List<HistoryEntry> entries,
  ) {
    final values = [for (final e in entries) e.spermConcentration!];
    final color = Theme.of(context).colorScheme.primary;
    final isLow = values.last < concentrationMinimum;
    return TrendCard(
      title: 'Sperm Concentration',
      color: color,
      latest: '${_num(values.last)} M/mL',
      pill: StatusPill(
        size: StatusPillSize.compact,
        kind: isLow ? StatusKind.bphFlagged : StatusKind.normal,
        label: isLow ? 'Low' : 'Optimal',
      ),
      legend: 'WHO Lower Reference: ≥ ${_num(concentrationMinimum)} M/mL',
      chart: TrendChart(
        height: 130,
        lineColor: color,
        referenceLow: concentrationMinimum,
        referenceIsMinimum: true,
        semanticLabel: 'Sperm concentration trend, latest ${_num(values.last)}',
        points: [
          for (var i = 0; i < values.length; i++)
            TrendPoint(
              value: values[i],
              label: i == values.length - 1
                  ? '${_num(values[i])}M/mL'
                  : '${_num(values[i])}M',
            ),
        ],
      ),
    );
  }

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  /// Dates under the first and middle points; values on the last point and on
  /// any out-of-range point, as in the design.
  static String? _phLabel(List<HistoryEntry> entries, int i, double v) {
    if (i == entries.length - 1 || v < phMinimum) return v.toStringAsFixed(1);
    if (i == 0 || i == entries.length ~/ 2) {
      final at = entries[i].createdAt;
      if (at != null) return '${_months[at.month - 1]} ${at.day}';
    }
    return null;
  }

  final String title;
  final Color color;
  final String latest;
  final Widget pill;
  final String legend;
  final Widget chart;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final stackPill = MediaQuery.textScalerOf(context).scale(15) > 17;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: scheme.surfaceContainerHigh),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.titleSmall.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: stackPill ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                latest,
                style: AppTypography.titleSmall.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              // At the default text size the pill shares the title's row. A
              // larger size would squeeze the title into a few characters, so
              // the pill drops to its own line instead.
              if (!stackPill) ...[const SizedBox(width: AppSpacing.xs), pill],
            ],
          ),
          if (stackPill) ...[
            const SizedBox(height: AppSpacing.xxs),
            Align(alignment: Alignment.centerRight, child: pill),
          ],
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Container(
                width: 18,
                height: 10,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(child: Text(legend, style: AppTypography.caption)),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          chart,
        ],
      ),
    );
  }
}

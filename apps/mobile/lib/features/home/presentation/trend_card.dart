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
/// pill, the WHO reference legend, then the trend chart. With a single result
/// a short note takes the chart's place (D15): one dot is not a trend.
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
      chart: _chartOrNote(
        entries,
        TrendChart(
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
      chart: _chartOrNote(
        entries,
        TrendChart(
          height: 130,
          lineColor: color,
          referenceLow: concentrationMinimum,
          referenceIsMinimum: true,
          semanticLabel:
              'Sperm concentration trend, latest ${_num(values.last)}',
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

  /// [chart] for two or more results; the first-result note for exactly one.
  static Widget _chartOrNote(List<HistoryEntry> entries, Widget chart) =>
      entries.length == 1
      ? _FirstResultNote(at: entries.single.createdAt)
      : chart;

  /// "Oct 1", the format the chart's date labels use.
  static String _date(DateTime at) => '${_months[at.month - 1]} ${at.day}';

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  /// Dates under the first and middle points (when the entry has one); every
  /// other point shows its value.
  static String _phLabel(List<HistoryEntry> entries, int i, double v) {
    if (i == 0 || i == entries.length ~/ 2) {
      final at = entries[i].createdAt;
      if (at != null && i != entries.length - 1 && v >= phMinimum) {
        return _date(at);
      }
    }
    return v.toStringAsFixed(1);
  }

  final String title;
  final Color color;
  final String latest;
  final StatusPill pill;
  final String legend;
  final Widget chart;

  static final _titleStyle = AppTypography.titleSmall.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w600,
  );
  static final _valueStyle = AppTypography.titleSmall.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w700,
  );

  /// Home.png leaves about 54 px here. The 15 px title cannot reach that
  /// beside the value and the pill at 393, so the floor is 30.
  static const _minTitleGap = 30.0;

  static double _textWidth(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
          _header(context),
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

  /// Dot and title, the latest value, and the status pill. The title wraps
  /// between words at its natural size and never breaks inside a word. If its
  /// longest word does not fit beside the value and pill, the pill drops
  /// below; if it still does not fit beside the value, the value and pill
  /// both drop below the title. A title that fits on one line keeps at least
  /// [_minTitleGap] from the value, moving the pill below to get it.
  Widget _header(BuildContext context) {
    final dot = Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
    final titleText = Text(title, style: _titleStyle, maxLines: 2);
    final valueText = Text(latest, style: _valueStyle);
    const gap = AppSpacing.xs;

    return LayoutBuilder(
      builder: (context, constraints) {
        final longestWord = title
            .split(' ')
            .map((w) => _textWidth(context, w, _titleStyle))
            .reduce((a, b) => a > b ? a : b);
        final beside =
            constraints.maxWidth -
            (12 + gap) -
            _textWidth(context, latest, _valueStyle) -
            gap;
        final pillWidth = pill.compactWidth(context);
        final oneLine = _textWidth(context, title, _titleStyle);
        final besidePill = beside - pillWidth - gap;
        final fitsOneLineTight =
            besidePill >= oneLine && besidePill - oneLine < _minTitleGap;

        if (!(fitsOneLineTight && beside - oneLine >= _minTitleGap) &&
            besidePill >= longestWord) {
          return Row(
            children: [
              dot,
              const SizedBox(width: gap),
              Expanded(child: titleText),
              valueText,
              const SizedBox(width: gap),
              pill,
            ],
          );
        }
        if (fitsOneLineTight || beside >= longestWord) {
          return Column(
            children: [
              Row(
                children: [
                  dot,
                  const SizedBox(width: gap),
                  Expanded(child: titleText),
                  valueText,
                ],
              ),
              const SizedBox(height: AppSpacing.xxs),
              Align(alignment: Alignment.centerRight, child: pill),
            ],
          );
        }
        return Column(
          children: [
            Row(
              children: [
                dot,
                const SizedBox(width: gap),
                Expanded(child: titleText),
              ],
            ),
            const SizedBox(height: AppSpacing.xxs),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: gap,
                runSpacing: AppSpacing.xxs,
                children: [valueText, pill],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Stands in for the chart when a card has one result: a trend icon, what
/// happens next, and the date of that result (when it has one). The text wraps
/// between words at any text size and never shrinks.
class _FirstResultNote extends StatelessWidget {
  const _FirstResultNote({required this.at});

  final DateTime? at;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.show_chart, size: 20, color: scheme.primary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your trend appears after your next test.',
                  style: AppTypography.body.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                  ),
                ),
                if (at != null)
                  Text(
                    'First result: ${TrendCard._date(at!)}',
                    style: AppTypography.caption,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

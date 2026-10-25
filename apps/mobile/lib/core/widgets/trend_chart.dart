import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// One reading on a [TrendChart].
@immutable
class TrendPoint {
  const TrendPoint({required this.value});

  final double value;
}

/// One label on the left value axis.
class TrendTick {
  const TrendTick({required this.value, required this.label, required this.y});

  final double value;
  final String label;

  /// Vertical position of the tick inside the chart.
  final double y;
}

/// Where the painter puts things for a given size; also what tests read.
class TrendChartLayout {
  const TrendChartLayout({
    required this.points,
    this.band,
    this.ticks = const [],
    this.axisWidth = 0,
  });

  final List<Offset> points;
  final Rect? band;
  final List<TrendTick> ticks;

  /// Width of the left gutter the tick labels sit in.
  final double axisWidth;
}

/// Line chart with an optional reference band, a left value axis and an
/// outlier colour, drawn with `CustomPainter` (no chart dependency). The axis
/// labels are `Text` widgets; the reference value is always one of them.
class TrendChart extends StatelessWidget {
  const TrendChart({
    super.key,
    required this.points,
    this.referenceLow,
    this.referenceHigh,
    this.referenceIsMinimum = false,
    this.lineColor,
    this.isOutlier,
    this.height = 140,
    this.semanticLabel,
  });

  final List<TrendPoint> points;
  final double? referenceLow;
  final double? referenceHigh;

  /// Treats [referenceLow] as a lower threshold with no upper bound (pH >= 7.2,
  /// concentration >= 16): a dashed threshold line with the normal side shaded
  /// above it. Off by default, so a lone [referenceLow] draws nothing.
  final bool referenceIsMinimum;

  /// Defaults to `chartPh`.
  final Color? lineColor;

  /// Defaults to "outside the reference band" when a band is given.
  final bool Function(TrendPoint point)? isOutlier;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final zmen = context.zmen;
    final color = lineColor ?? zmen.chartPh;

    bool outlier(TrendPoint p) {
      if (isOutlier != null) return isOutlier!(p);
      if (referenceIsMinimum && referenceLow != null) {
        return p.value < referenceLow!;
      }
      if (referenceLow == null || referenceHigh == null) return false;
      return p.value < referenceLow! || p.value > referenceHigh!;
    }

    final painter = TrendChartPainter(
      points: points,
      referenceLow: referenceLow,
      referenceHigh: referenceHigh,
      referenceIsMinimum: referenceIsMinimum,
      lineColor: color,
      outlierColor: zmen.chartOutlier,
      labelStyle: AppTypography.caption.copyWith(
        fontSize: 11,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      textScaler: MediaQuery.textScalerOf(context),
      outliers: [
        for (var i = 0; i < points.length; i++)
          if (outlier(points[i])) i,
      ],
    );

    return Semantics(
      label: semanticLabel,
      image: true,
      excludeSemantics: semanticLabel != null,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: LayoutBuilder(
          builder: (context, box) {
            final ticks = painter.layout(Size(box.maxWidth, height)).ticks;
            return Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: painter)),
                for (final t in ticks)
                  Positioned(
                    left: 0,
                    top: t.y,
                    child: FractionalTranslation(
                      translation: const Offset(0, -0.5),
                      child: Text(
                        t.label,
                        style: painter.labelStyle,
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class TrendChartPainter extends CustomPainter {
  const TrendChartPainter({
    required this.points,
    required this.lineColor,
    required this.outlierColor,
    required this.labelStyle,
    required this.outliers,
    this.textScaler = TextScaler.noScaling,
    this.referenceLow,
    this.referenceHigh,
    this.referenceIsMinimum = false,
  });

  final List<TrendPoint> points;
  final double? referenceLow;
  final double? referenceHigh;
  final bool referenceIsMinimum;
  final Color lineColor;
  final Color outlierColor;
  final TextStyle labelStyle;
  final TextScaler textScaler;

  /// Indices into [points] drawn in the outlier colour.
  final List<int> outliers;

  static const _padX = 16.0;
  static const _padTop = 12.0;
  static const _padBottom = 12.0;
  static const _axisGap = 8.0;
  static const _maxTicks = 4;

  /// Pure layout, separate from painting so it can be checked directly.
  TrendChartLayout layout(Size size) {
    final hasBand = referenceLow != null && referenceHigh != null;
    final hasMinimum = referenceIsMinimum && referenceLow != null;
    final values = [
      for (final p in points) p.value,
      ?referenceLow,
      ?referenceHigh,
    ];
    if (values.isEmpty) return const TrendChartLayout(points: []);

    final axis = _Axis.fit(values.reduce(math.min), values.reduce(math.max));
    final lo = axis.min;
    final hi = axis.max;

    final plotTop = _padTop;
    final plotHeight = math.max(0.0, size.height - _padTop - _padBottom);
    double y(double v) => plotTop + (1 - (v - lo) / (hi - lo)) * plotHeight;

    final decimals = math.max(axis.decimals, _decimals(referenceLow));
    final labelHeight = _measure('0').height;
    final mid = (axis.min + axis.max) / 2;
    final candidates = <double>[
      ?referenceLow,
      ?referenceHigh,
      axis.max,
      axis.min,
      // Grid values in between, the one nearest the middle first.
      ...(<double>[
        for (
          var v = axis.min + axis.step;
          v < axis.max - axis.step / 2;
          v += axis.step
        )
          v,
      ]..sort((a, b) => (a - mid).abs().compareTo((b - mid).abs()))),
    ];
    final ticks = <TrendTick>[];
    for (final v in candidates) {
      final ty = y(v);
      if (ticks.length == _maxTicks) break;
      if (ticks.any((t) => (t.y - ty).abs() < labelHeight + 2)) continue;
      ticks.add(TrendTick(value: v, label: v.toStringAsFixed(decimals), y: ty));
    }
    ticks.sort((a, b) => a.y.compareTo(b.y));
    var axisWidth = 0.0;
    for (final t in ticks) {
      axisWidth = math.max(axisWidth, _measure(t.label).width);
    }

    final plotLeft = axisWidth + _axisGap + _padX / 2;
    final plotWidth = math.max(0.0, size.width - plotLeft - _padX);
    double x(int i) => points.length == 1
        ? plotLeft + plotWidth / 2
        : plotLeft + plotWidth * i / (points.length - 1);

    return TrendChartLayout(
      points: [
        for (var i = 0; i < points.length; i++)
          Offset(x(i), y(points[i].value)),
      ],
      band: hasBand
          ? Rect.fromLTRB(0, y(referenceHigh!), size.width, y(referenceLow!))
          : hasMinimum
          ? Rect.fromLTRB(0, plotTop, size.width, y(referenceLow!))
          : null,
      ticks: ticks,
      axisWidth: axisWidth,
    );
  }

  Size _measure(String text) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: labelStyle),
      textScaler: textScaler,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    return tp.size;
  }

  static int _decimals(double? v) {
    if (v == null || v == v.roundToDouble()) return 0;
    final s = v.toString();
    final dot = s.indexOf('.');
    return dot < 0 ? 0 : math.min(2, s.length - dot - 1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final l = layout(size);

    final band = l.band;
    if (band != null) {
      canvas.drawRect(band, Paint()..color = lineColor.withValues(alpha: 0.08));
      final edge = Paint()
        ..color = lineColor.withValues(alpha: 0.25)
        ..strokeWidth = 1;
      if (referenceIsMinimum) {
        _dashedLine(canvas, band.bottomLeft, band.bottomRight, edge);
      } else {
        canvas.drawLine(band.topLeft, band.topRight, edge);
        canvas.drawLine(band.bottomLeft, band.bottomRight, edge);
      }
    }

    if (l.points.isEmpty) return;

    if (l.points.length > 1) {
      final line = Path()..moveTo(l.points.first.dx, l.points.first.dy);
      for (final p in l.points.skip(1)) {
        line.lineTo(p.dx, p.dy);
      }
      final area = Path.from(line)
        ..lineTo(l.points.last.dx, size.height - _padBottom)
        ..lineTo(l.points.first.dx, size.height - _padBottom)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              lineColor.withValues(alpha: 0.16),
              lineColor.withValues(alpha: 0),
            ],
          ).createShader(Offset.zero & size),
      );
      canvas.drawPath(
        line,
        Paint()
          ..color = lineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }

    for (var i = 0; i < l.points.length; i++) {
      final isOut = outliers.contains(i);
      final isLast = i == l.points.length - 1;
      final color = isOut ? outlierColor : lineColor;
      final c = l.points[i];
      canvas.drawCircle(
        c,
        5,
        Paint()..color = isLast && !isOut ? color : Colors.white,
      );
      canvas.drawCircle(
        c,
        5,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  static void _dashedLine(Canvas canvas, Offset a, Offset b, Paint paint) {
    const dash = 4.0;
    const gap = 3.0;
    for (var x = a.dx; x < b.dx; x += dash + gap) {
      canvas.drawLine(
        Offset(x, a.dy),
        Offset(math.min(x + dash, b.dx), a.dy),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(TrendChartPainter old) =>
      old.points != points ||
      old.referenceLow != referenceLow ||
      old.referenceHigh != referenceHigh ||
      old.referenceIsMinimum != referenceIsMinimum ||
      old.lineColor != lineColor ||
      old.outlierColor != outlierColor ||
      old.labelStyle != labelStyle ||
      old.textScaler != textScaler ||
      old.outliers.length != outliers.length ||
      !_sameInts(old.outliers, outliers);

  static bool _sameInts(List<int> a, List<int> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Round value-axis bounds: a step of 1, 2 or 5 times a power of ten, no larger
/// than half the range.
class _Axis {
  const _Axis(this.min, this.max, this.step, this.decimals);

  final double min;
  final double max;
  final double step;
  final int decimals;

  factory _Axis.fit(double lo, double hi) {
    if (hi == lo) {
      final pad = lo == 0 ? 1.0 : lo.abs() * 0.1;
      lo -= pad;
      hi += pad;
    }
    final raw = (hi - lo) / 2;
    final power = (math.log(raw) / math.ln10).floor();
    final base = math.pow(10, power).toDouble();
    var step = base;
    for (final m in const [2, 5]) {
      if (base * m <= raw * (1 + 1e-9)) step = base * m;
    }
    double snap(double v) => (v * 1e6).roundToDouble() / 1e6;
    final min = snap((lo / step + 1e-9).floorToDouble() * step);
    final count = ((hi - min) / step - 1e-9).ceil();
    return _Axis(min, snap(min + count * step), step, math.max(0, -power));
  }
}

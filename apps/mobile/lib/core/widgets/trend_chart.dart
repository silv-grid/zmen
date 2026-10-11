import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// One reading on a [TrendChart].
@immutable
class TrendPoint {
  const TrendPoint({required this.value, this.label});

  final double value;

  /// Text drawn next to the point (a date or the value itself).
  final String? label;
}

/// Where the painter puts things for a given size; also what tests read.
class TrendChartLayout {
  const TrendChartLayout({required this.points, this.band});

  final List<Offset> points;
  final Rect? band;
}

/// Line chart with an optional reference band, labelled points and an outlier
/// colour, drawn with `CustomPainter` (no chart dependency).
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
      labelColor: Theme.of(context).colorScheme.onSurfaceVariant,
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
        child: CustomPaint(painter: painter),
      ),
    );
  }
}

class TrendChartPainter extends CustomPainter {
  const TrendChartPainter({
    required this.points,
    required this.lineColor,
    required this.outlierColor,
    required this.labelColor,
    required this.outliers,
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
  final Color labelColor;

  /// Indices into [points] drawn in the outlier colour.
  final List<int> outliers;

  static const _padX = 16.0;
  static const _padTop = 24.0;
  static const _padBottom = 26.0;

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

    var lo = values.reduce(math.min);
    var hi = values.reduce(math.max);
    if (hi == lo) {
      lo -= 1;
      hi += 1;
    }

    final plotTop = _padTop;
    final plotHeight = math.max(0.0, size.height - _padTop - _padBottom);
    final plotWidth = math.max(0.0, size.width - 2 * _padX);

    double y(double v) => plotTop + (1 - (v - lo) / (hi - lo)) * plotHeight;
    double x(int i) => points.length == 1
        ? size.width / 2
        : _padX + plotWidth * i / (points.length - 1);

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
    );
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

      final label = points[i].label;
      if (label != null) {
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: AppTypography.caption.copyWith(
              fontSize: 11,
              fontWeight: isOut || isLast ? FontWeight.w700 : FontWeight.w400,
              color: isOut ? outlierColor : labelColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final dx = (c.dx - tp.width / 2).clamp(0.0, size.width - tp.width);
        final dy = isOut ? c.dy - 8 - tp.height : c.dy + 8;
        tp.paint(canvas, Offset(dx, dy));
      }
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
      old.labelColor != labelColor ||
      old.outliers.length != outliers.length ||
      !_sameInts(old.outliers, outliers);

  static bool _sameInts(List<int> a, List<int> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

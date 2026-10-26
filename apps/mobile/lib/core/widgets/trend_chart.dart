import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// One reading on a [TrendChart].
@immutable
class TrendPoint {
  const TrendPoint({required this.value, this.label});

  final double value;

  /// Text shown next to the point (a date or the value itself). No label, no
  /// text.
  final String? label;
}

/// A [TrendPoint.label] with the box [TrendChartPainter.layout] gave it.
class TrendLabel {
  const TrendLabel({
    required this.index,
    required this.text,
    required this.rect,
    required this.style,
  });

  /// Index into the chart's points.
  final int index;
  final String text;

  /// Inside the chart box, clear of the line, every marker, the reference line
  /// and every other label.
  final Rect rect;
  final TextStyle style;
}

/// Where the painter puts things for a given size; also what tests read.
class TrendChartLayout {
  const TrendChartLayout({
    required this.points,
    this.band,
    this.labels = const [],
    this.plotBottom = 0,
  });

  final List<Offset> points;
  final Rect? band;
  final List<TrendLabel> labels;

  /// Lowest y a point can take; the area fill stops here.
  final double plotBottom;
}

/// Line chart with an optional reference band, a label beside each point and
/// an outlier colour, drawn with `CustomPainter` (no chart dependency). The
/// labels are `Text` widgets placed above or below their point, whichever side
/// is clear of the line.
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
      // Resolved against the ambient style so the painter measures exactly
      // what the `Text` widgets draw.
      labelStyle: DefaultTextStyle.of(context).style.merge(
        AppTypography.caption.copyWith(
          fontSize: 11,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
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
            final labels = painter.layout(Size(box.maxWidth, height)).labels;
            return Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: painter)),
                for (final l in labels)
                  Positioned(
                    left: l.rect.left,
                    top: l.rect.top,
                    child: Text(
                      l.text,
                      style: l.style,
                      maxLines: 1,
                      softWrap: false,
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
  static const _pad = 12.0;

  /// Distance from a point's centre to the near edge of its label.
  static const _labelGap = 8.0;

  /// Extra clearance kept between a label and the line, markers, reference
  /// line and other labels.
  static const _labelMargin = 2.0;
  static const _markerRadius = 5.0;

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

    // Room above and below the plot for a label on its outermost points.
    final hasLabels = points.any((p) => p.label != null);
    final labelHeight = _measure('0', labelStyle).height;
    final pad = hasLabels ? labelHeight + _labelGap + _labelMargin : _pad;

    final plotTop = pad;
    final plotBottom = size.height - pad;
    final plotHeight = math.max(0.0, plotBottom - plotTop);
    final plotWidth = math.max(0.0, size.width - 2 * _padX);

    double y(double v) => plotTop + (1 - (v - lo) / (hi - lo)) * plotHeight;
    double x(int i) => points.length == 1
        ? size.width / 2
        : _padX + plotWidth * i / (points.length - 1);

    final pts = [
      for (var i = 0; i < points.length; i++) Offset(x(i), y(points[i].value)),
    ];
    final band = hasBand
        ? Rect.fromLTRB(0, y(referenceHigh!), size.width, y(referenceLow!))
        : hasMinimum
        ? Rect.fromLTRB(0, plotTop, size.width, y(referenceLow!))
        : null;

    return TrendChartLayout(
      points: pts,
      band: band,
      labels: hasLabels ? _placeLabels(size, pts, band) : const [],
      plotBottom: plotBottom,
    );
  }

  TextStyle _styleOf(int i) {
    final emphasised = outliers.contains(i) || i == points.length - 1;
    return labelStyle.copyWith(
      fontWeight: emphasised ? FontWeight.w700 : FontWeight.w400,
      color: outliers.contains(i) ? outlierColor : labelStyle.color,
    );
  }

  /// Puts each label above or below its point, on whichever side (and, failing
  /// that, shifted sideways) keeps it off the line, every marker, the
  /// reference line and the labels already placed. The last and first points
  /// go first, then out-of-range ones, then the rest. Those three kinds fall
  /// back to the nearest clear spot farther out; any other label with no clear
  /// spot near its point is dropped, so the important ones win.
  List<TrendLabel> _placeLabels(Size size, List<Offset> pts, Rect? band) {
    final bounds = Offset.zero & size;
    final obstacles = [
      for (final p in pts)
        Rect.fromCircle(center: p, radius: _markerRadius + 1),
    ];
    final lineSamples = <Offset>[
      for (var i = 0; i + 1 < pts.length; i++)
        for (
          var k = 0, n = math.max(1, (pts[i + 1] - pts[i]).distance.ceil());
          k <= n;
          k++
        )
          Offset.lerp(pts[i], pts[i + 1], k / n)!,
    ];
    final referenceYs = <double>[
      if (band != null) band.bottom,
      if (band != null && !referenceIsMinimum) band.top,
    ];

    bool clear(Rect r, List<Rect> placed) {
      if (r.left < bounds.left ||
          r.right > bounds.right ||
          r.top < bounds.top ||
          r.bottom > bounds.bottom) {
        return false;
      }
      final padded = r.inflate(_labelMargin);
      if (obstacles.any(padded.overlaps)) return false;
      if (placed.any(padded.overlaps)) return false;
      if (referenceYs.any(
        (ry) => r.top - _labelMargin < ry && r.bottom + _labelMargin > ry,
      )) {
        return false;
      }
      return !lineSamples.any(padded.contains);
    }

    int rank(int i) {
      if (i == pts.length - 1) return 0;
      if (i == 0) return 1;
      if (outliers.contains(i)) return 2;
      return 3;
    }

    final order = [
      for (var i = 0; i < pts.length; i++)
        if (points[i].label != null) i,
    ]..sort((a, b) => rank(a) != rank(b) ? rank(a) - rank(b) : a - b);

    final placed = <Rect>[];
    final labels = <TrendLabel>[];
    for (final i in order) {
      final style = _styleOf(i);
      final text = points[i].label!;
      final box = _measure(text, style);
      final c = pts[i];

      // A peak takes its label above, a trough below.
      final neighbours = [
        if (i > 0) pts[i - 1].dy,
        if (i + 1 < pts.length) pts[i + 1].dy,
      ];
      final peak =
          neighbours.isEmpty ||
          neighbours.reduce((a, b) => a + b) / neighbours.length >= c.dy;
      final shift = box.width / 2 + 3;
      // Closest first: straight above or below, then sideways, then a little
      // farther out.
      final tries = <(bool, double, double)>[
        for (final lift in const [0.0, 3.0, 6.0, 9.0])
          for (final above in [peak, !peak])
            for (final dx in [0.0, -shift / 2, shift / 2, -shift, shift])
              (above, dx, lift),
      ];
      Rect? spot;
      for (final (above, dx, lift) in tries) {
        final left = (c.dx + dx - box.width / 2)
            .clamp(0.0, math.max(0.0, size.width - box.width))
            .toDouble();
        final gap = _labelGap + lift;
        final top = above ? c.dy - gap - box.height : c.dy + gap;
        final rect = Rect.fromLTWH(left, top, box.width, box.height);
        if (clear(rect, placed)) {
          spot = rect;
          break;
        }
      }
      // First, last and out-of-range labels are never dropped for want of a
      // near spot: they take the closest clear one in the point's column,
      // beside the point or farther up or down. The strips reserved above and
      // below the plot hold no line, marker or reference line, so the first
      // two labels always find one there.
      if (spot == null && rank(i) <= 2) {
        spot = _nearestClear(size, c, box, (r) => clear(r, placed));
      }
      if (spot != null) {
        placed.add(spot);
        labels.add(TrendLabel(index: i, text: text, rect: spot, style: style));
      }
    }
    return labels..sort((a, b) => a.index - b.index);
  }

  /// The clear spot closest to [c] for a [box]-sized label that ends at most
  /// [_labelGap] to either side of [c], or null if there is none.
  static Rect? _nearestClear(
    Size size,
    Offset c,
    Size box,
    bool Function(Rect) clear,
  ) {
    const step = 2.0;
    final maxLeft = math.max(0.0, size.width - box.width);
    final maxTop = math.max(0.0, size.height - box.height);
    final lefts = {
      for (
        var l = c.dx - box.width - _labelGap;
        l <= c.dx + _labelGap;
        l += step
      )
        l.clamp(0.0, maxLeft).toDouble(),
    };
    final tops = [for (var t = 0.0; t < maxTop; t += step) t, maxTop];
    double distance(Rect r) {
      final dx = math.max(math.max(r.left - c.dx, c.dx - r.right), 0.0);
      final dy = math.max(math.max(r.top - c.dy, c.dy - r.bottom), 0.0);
      return dx * dx + dy * dy;
    }

    final candidates = [
      for (final l in lefts)
        for (final t in tops) Rect.fromLTWH(l, t, box.width, box.height),
    ]..sort((a, b) => distance(a).compareTo(distance(b)));
    for (final r in candidates) {
      if (clear(r)) return r;
    }
    return null;
  }

  Size _measure(String text, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textScaler: textScaler,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final size = tp.size;
    tp.dispose();
    return size;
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
        ..lineTo(l.points.last.dx, l.plotBottom)
        ..lineTo(l.points.first.dx, l.plotBottom)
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

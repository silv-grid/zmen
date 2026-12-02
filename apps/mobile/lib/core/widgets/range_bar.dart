import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Biomarker scale for Reports: a track, an optional highlighted reference
/// window (or a single threshold tick) and a value marker.
///
/// Reference windows and thresholds come from `docs/SCORING.md` through the
/// caller; this widget invents none.
class RangeBar extends StatelessWidget {
  const RangeBar({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    this.referenceStart,
    this.referenceEnd,
    this.threshold,
    this.markerLabel,
    this.startCaption,
    this.endCaption,
    this.semanticLabel,
    this.caretMarker = false,
  }) : _progress = false;

  /// Filled bar from 0 to [value] with an optional [threshold] tick: the
  /// concentration style on Reports.
  const RangeBar.progress({
    super.key,
    required this.value,
    required this.max,
    this.threshold,
    this.semanticLabel,
  }) : min = 0,
       referenceStart = null,
       referenceEnd = null,
       markerLabel = null,
       startCaption = null,
       endCaption = null,
       caretMarker = false,
       _progress = true;

  final double value;
  final double min;
  final double max;
  final double? referenceStart;
  final double? referenceEnd;

  /// A single threshold, drawn as a tick. Used when there is no window.
  final double? threshold;

  /// Text under the marker ("7.4").
  final String? markerLabel;
  final String? startCaption;
  final String? endCaption;
  final String? semanticLabel;

  /// Reports style: no circle on the track, a small caret and the
  /// [markerLabel] under it. With only a [referenceStart] the window runs to
  /// the end of the scale.
  final bool caretMarker;
  final bool _progress;

  double _fraction(double v) =>
      max == min ? 0 : ((v - min) / (max - min)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasWindow = referenceStart != null;

    final painter = RangeBarPainter(
      trackColor: _progress
          ? scheme.surfaceContainerLow
          : scheme.surfaceContainerHigh,
      windowColor: scheme.primaryContainer,
      fillColor: scheme.primary,
      markerColor: scheme.primary,
      thresholdColor: scheme.onSurfaceVariant,
      markerFraction: _progress || caretMarker ? null : _fraction(value),
      fillFraction: _progress ? _fraction(value) : null,
      windowStart: hasWindow ? _fraction(referenceStart!) : null,
      windowEnd: hasWindow
          ? (referenceEnd == null ? 1.0 : _fraction(referenceEnd!))
          : null,
      thresholdFraction: threshold == null ? null : _fraction(threshold!),
    );

    return Semantics(
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 12, child: CustomPaint(painter: painter)),
          if (markerLabel != null)
            Align(
              alignment: Alignment(_fraction(value) * 2 - 1, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (caretMarker)
                    Icon(Icons.arrow_drop_up, size: 16, color: scheme.primary)
                  else
                    const SizedBox(height: AppSpacing.xxs),
                  Text(
                    markerLabel!,
                    style: AppTypography.caption.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          if (startCaption != null || endCaption != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(startCaption ?? '', style: AppTypography.caption),
                  Text(endCaption ?? '', style: AppTypography.caption),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Paints the track, window or fill, threshold tick and marker. Fractions are
/// 0..1 along the track; null means "not drawn".
class RangeBarPainter extends CustomPainter {
  const RangeBarPainter({
    required this.trackColor,
    required this.windowColor,
    required this.fillColor,
    required this.markerColor,
    required this.thresholdColor,
    this.markerFraction,
    this.fillFraction,
    this.windowStart,
    this.windowEnd,
    this.thresholdFraction,
  });

  final Color trackColor;
  final Color windowColor;
  final Color fillColor;
  final Color markerColor;
  final Color thresholdColor;
  final double? markerFraction;
  final double? fillFraction;
  final double? windowStart;
  final double? windowEnd;
  final double? thresholdFraction;

  @override
  void paint(Canvas canvas, Size size) {
    const trackHeight = 8.0;
    final top = (size.height - trackHeight) / 2;
    final track = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, top, size.width, trackHeight),
      const Radius.circular(trackHeight / 2),
    );
    canvas.drawRRect(track, Paint()..color = trackColor);

    canvas.save();
    canvas.clipRRect(track);
    if (windowStart != null && windowEnd != null) {
      canvas.drawRect(
        Rect.fromLTRB(
          windowStart! * size.width,
          top,
          windowEnd! * size.width,
          top + trackHeight,
        ),
        Paint()..color = windowColor,
      );
    }
    if (fillFraction != null) {
      canvas.drawRect(
        Rect.fromLTWH(0, top, fillFraction! * size.width, trackHeight),
        Paint()..color = fillColor,
      );
    }
    canvas.restore();

    if (thresholdFraction != null) {
      final x = thresholdFraction! * size.width;
      canvas.drawLine(
        Offset(x, top - 2),
        Offset(x, top + trackHeight + 2),
        Paint()
          ..color = thresholdColor
          ..strokeWidth = 1.5,
      );
    }

    if (markerFraction != null) {
      const r = 6.0;
      final x = markerFraction!.clamp(0.0, 1.0) * (size.width - 2 * r) + r;
      final centre = Offset(x, size.height / 2);
      canvas.drawCircle(centre, r, Paint()..color = Colors.white);
      canvas.drawCircle(
        centre,
        r,
        Paint()
          ..color = markerColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
  }

  @override
  bool shouldRepaint(RangeBarPainter old) =>
      old.trackColor != trackColor ||
      old.windowColor != windowColor ||
      old.fillColor != fillColor ||
      old.markerColor != markerColor ||
      old.thresholdColor != thresholdColor ||
      old.markerFraction != markerFraction ||
      old.fillFraction != fillFraction ||
      old.windowStart != windowStart ||
      old.windowEnd != windowEnd ||
      old.thresholdFraction != thresholdFraction;
}

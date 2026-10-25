import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Icon + label on the left, bold value + unit on the right (History cards).
class MetricRow extends StatelessWidget {
  const MetricRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.unit,
    this.muted = false,
    this.outlier = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? unit;

  /// Italic, secondary colour: "Not recorded".
  final bool muted;

  /// Out of the reference range: tints the icon `error`. The value stays dark
  /// (History.png).
  final bool outlier;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tint = outlier ? scheme.error : scheme.primary;
    final valueStyle = muted
        ? AppTypography.caption.copyWith(
            fontSize: 14,
            fontStyle: FontStyle.italic,
          )
        : AppTypography.body.copyWith(
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          );

    return Semantics(
      container: true,
      label: '$label ${unit == null ? value : '$value $unit'}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(icon, size: 16, color: tint),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final valueText = Text(value, style: valueStyle);
                  final unitText = unit == null
                      ? null
                      : Text(unit!, style: AppTypography.caption);
                  final valueGroup = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      valueText,
                      if (unitText != null) ...[
                        const SizedBox(width: AppSpacing.xxs),
                        unitText,
                      ],
                    ],
                  );
                  final needed =
                      _width(context, label, AppTypography.body) +
                      AppSpacing.xs +
                      _width(context, value, valueStyle) +
                      (unit == null
                          ? 0
                          : AppSpacing.xxs +
                                _width(context, unit!, AppTypography.caption));
                  // Large text: the value drops below the label instead of
                  // squeezing the label until it breaks inside a word.
                  if (needed > constraints.maxWidth) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: AppTypography.body),
                        valueGroup,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: Text(label, style: AppTypography.body)),
                      valueGroup,
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Width of [text] on one line at the current text scale.
  static double _width(BuildContext context, String text, TextStyle style) {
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
}

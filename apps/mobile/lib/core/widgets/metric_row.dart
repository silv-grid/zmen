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
            Expanded(child: Text(label, style: AppTypography.body)),
            Text(
              value,
              style: muted
                  ? AppTypography.caption.copyWith(
                      fontSize: 14,
                      fontStyle: FontStyle.italic,
                    )
                  : AppTypography.body.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
            ),
            if (unit != null) ...[
              const SizedBox(width: AppSpacing.xxs),
              Text(unit!, style: AppTypography.caption),
            ],
          ],
        ),
      ),
    );
  }
}

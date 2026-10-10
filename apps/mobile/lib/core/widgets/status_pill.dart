import 'package:flutter/material.dart';

import '../theme/theme.dart';

enum StatusKind { normal, bphFlagged, unknown }

/// Verdict pill: Normal, BPH Flagged, Unknown (assumed). Meaning is carried
/// by the icon and the label as well as the colour.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.kind, this.label});

  final StatusKind kind;

  /// Overrides the default label ("Optimal", for instance).
  final String? label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground, icon, text) = switch (kind) {
      StatusKind.normal => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
        Icons.check_circle_outline,
        'Normal',
      ),
      StatusKind.bphFlagged => (
        scheme.errorContainer,
        scheme.onErrorContainer,
        Icons.warning_amber_rounded,
        'BPH Flagged',
      ),
      StatusKind.unknown => (
        scheme.surfaceContainer,
        scheme.onSurfaceVariant,
        Icons.help_outline,
        'Unknown',
      ),
    };
    final shown = label ?? text;

    return Semantics(
      label: shown,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: background,
          shape: const StadiumBorder(),
        ).toBoxDecoration(),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 6,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: foreground),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                shown,
                style: AppTypography.button.copyWith(
                  fontSize: 13,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on ShapeDecoration {
  BoxDecoration toBoxDecoration() =>
      BoxDecoration(color: color, borderRadius: BorderRadius.circular(999));
}

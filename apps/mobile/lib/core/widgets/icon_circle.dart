import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Container and icon colour pairs from `docs/DESIGN.md` §1.1.
enum IconCircleTone {
  /// `primaryContainer` with `onPrimaryContainer`: badge circle.
  primary,

  /// `primarySoft` with `primary`: Call / Verified Patient.
  soft,

  /// `surfaceContainerLow` with `primary`: neutral icon circles.
  tonal,

  /// `tertiaryContainer` with `tertiary`: Testing Kit, hospital.
  tertiary,

  /// `tertiaryContainerSoft` with `tertiary`: Testing Kit Instructions.
  tertiarySoft,

  /// `secondaryContainer` with `secondary`: video visit, plus icon.
  secondary,

  /// `errorContainer` with `error`.
  danger,
}

/// A 40-48 dp circle holding a role-tinted icon.
class IconCircle extends StatelessWidget {
  const IconCircle({
    super.key,
    required this.icon,
    this.tone = IconCircleTone.tonal,
    this.size = 44,
  });

  final IconData icon;
  final IconCircleTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final zmen = context.zmen;
    final (background, foreground) = switch (tone) {
      IconCircleTone.primary => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      IconCircleTone.soft => (zmen.primarySoft, scheme.primary),
      IconCircleTone.tonal => (scheme.surfaceContainerLow, scheme.primary),
      IconCircleTone.tertiary => (scheme.tertiaryContainer, scheme.tertiary),
      IconCircleTone.tertiarySoft => (
        zmen.tertiaryContainerSoft,
        scheme.tertiary,
      ),
      IconCircleTone.secondary => (scheme.secondaryContainer, scheme.secondary),
      IconCircleTone.danger => (scheme.errorContainer, scheme.error),
    };

    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(color: background, shape: BoxShape.circle),
          child: Icon(icon, size: size * 0.5, color: foreground),
        ),
      ),
    );
  }
}

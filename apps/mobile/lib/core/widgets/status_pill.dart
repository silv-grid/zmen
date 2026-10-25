import 'package:flutter/material.dart';

import '../theme/theme.dart';

enum StatusKind { normal, bphFlagged, unknown }

/// [regular] is the verdict pill; [compact] is the small text-only tag used in
/// card headers (the trend cards on Home), where the title must stay on one
/// line.
enum StatusPillSize { regular, compact }

/// Verdict pill: Normal, BPH Flagged, Unknown (assumed). Meaning is carried
/// by the icon and the label as well as the colour.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.kind,
    this.label,
    this.size = StatusPillSize.regular,
  });

  final StatusKind kind;

  /// Overrides the default label ("Optimal", for instance).
  final String? label;

  final StatusPillSize size;

  static String _defaultText(StatusKind kind) => switch (kind) {
    StatusKind.normal => 'Normal',
    StatusKind.bphFlagged => 'BPH Flagged',
    StatusKind.unknown => 'Unknown',
  };

  static const _compactFontSize = 11.0;
  static const _compactPadding = EdgeInsets.symmetric(
    horizontal: 8,
    vertical: 3,
  );

  /// The width of a [StatusPillSize.compact] pill at the current text size,
  /// so a parent can decide whether it fits beside other content.
  double compactWidth(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(
        text: label ?? _defaultText(kind),
        style: AppTypography.button.copyWith(fontSize: _compactFontSize),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width + _compactPadding.horizontal;
  }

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
    final compact = size == StatusPillSize.compact;

    return Semantics(
      label: shown,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(compact ? 6 : 999),
        ),
        child: Padding(
          padding: compact
              ? _compactPadding
              : const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 6,
                ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!compact) ...[
                Icon(icon, size: 16, color: foreground),
                const SizedBox(width: AppSpacing.xxs),
              ],
              Text(
                shown,
                style: AppTypography.button.copyWith(
                  fontSize: compact ? _compactFontSize : 13,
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

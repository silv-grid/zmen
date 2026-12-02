import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// `surfaceContainerLow` panel with an info icon and caption text. Carries
/// disclaimers such as "screening support only, not a diagnosis".
class InfoNote extends StatelessWidget {
  const InfoNote({
    super.key,
    required String this.text,
    this.icon = Icons.info_outline,
    this.iconColor,
  }) : child = null,
       _error = false;

  /// Same panel around custom content (bullets, a link).
  const InfoNote.custom({
    super.key,
    required Widget this.child,
    this.icon = Icons.info_outline,
    this.iconColor,
  }) : text = null,
       _error = false;

  /// Inline error: `errorContainer` fill, `error` icon, `onErrorContainer`
  /// text. Announced to screen readers as a live region when it appears.
  const InfoNote.error({super.key, required String this.text})
    : child = null,
      icon = Icons.error_outline,
      iconColor = null,
      _error = true;

  final String? text;
  final Widget? child;
  final IconData icon;

  /// Defaults to `onSurfaceVariant`.
  final Color? iconColor;
  final bool _error;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final note = DecoratedBox(
      decoration: BoxDecoration(
        color: _error ? scheme.errorContainer : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.radiusInner),
      ),
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: 18,
                color:
                    iconColor ??
                    (_error ? scheme.error : scheme.onSurfaceVariant),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child:
                    child ??
                    Text(
                      text!,
                      style: AppTypography.caption.copyWith(
                        height: 1.5,
                        color: _error ? scheme.onErrorContainer : null,
                      ),
                    ),
              ),
            ],
          ),
        ),
      ),
    );

    return _error ? Semantics(liveRegion: true, child: note) : note;
  }
}

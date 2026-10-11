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
  }) : child = null;

  /// Same panel around custom content (bullets, a link).
  const InfoNote.custom({
    super.key,
    required Widget this.child,
    this.icon = Icons.info_outline,
    this.iconColor,
  }) : text = null;

  final String? text;
  final Widget? child;
  final IconData icon;

  /// Defaults to `onSurfaceVariant`.
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.radiusInner),
      ),
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: iconColor ?? scheme.onSurfaceVariant),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child:
                    child ??
                    Text(
                      text!,
                      style: AppTypography.caption.copyWith(height: 1.5),
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

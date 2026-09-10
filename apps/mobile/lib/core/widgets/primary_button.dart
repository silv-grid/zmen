import 'package:flutter/material.dart';

import '../theme/theme.dart';

enum AppButtonVariant { primary, secondary, ghost }

/// Ported from `PrimaryButton.js` (variant + loading + disabled states).
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null || loading;
    final isGhost = variant == AppButtonVariant.ghost;
    final isSecondary = variant == AppButtonVariant.secondary;

    final background = isGhost
        ? Colors.transparent
        : isSecondary
        ? AppColors.secondary
        : AppColors.primary;
    final foreground = isGhost ? AppColors.primary : AppColors.white;

    return SizedBox(
      width: double.infinity,
      height: 52,
      child: FilledButton(
        onPressed: disabled ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: background.withValues(alpha: 0.6),
          side: isGhost
              ? const BorderSide(color: AppColors.primary)
              : BorderSide.none,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
        ),
        child: loading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: foreground,
                ),
              )
            : Text(label, style: AppTypography.button.copyWith(color: foreground)),
      ),
    );
  }
}

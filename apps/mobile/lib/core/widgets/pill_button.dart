import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// The shared body of every pill button (`PrimaryButton`, `TonalButton`,
/// `DangerTonalButton`). Not exported: screens use the named variants.
///
/// States (`docs/DESIGN.md` §3): pressed darkens the fill by 8%, disabled
/// fades the whole control to 38%, and loading swaps the label for a spinner
/// at the same height so the layout does not jump while a scan uploads.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.background,
    required this.foreground,
    this.icon,
    this.loading = false,
    this.expand = true,
    this.outline,
    this.iconTrailing = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;
  final IconData? icon;
  final bool loading;
  final bool expand;

  /// Puts [icon] after the label instead of before it.
  final bool iconTrailing;

  /// Outline colour for the outlined variant; null means no border.
  final Color? outline;

  static const height = 52.0;
  static const disabledOpacity = 0.38;

  bool get _inert => onPressed == null || loading;

  @override
  Widget build(BuildContext context) {
    final pressed = Color.alphaBlend(
      Colors.black.withValues(alpha: 0.08),
      background,
    );

    final text = Text(
      label,
      // Two lines, not an ellipsis: a larger text size must not hide the
      // action's name.
      maxLines: label.contains(' ') ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: AppTypography.button.copyWith(color: foreground),
    );

    final content = loading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: foreground,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null && !iconTrailing) ...[
                Icon(icon, size: 20, color: foreground),
                const SizedBox(width: AppSpacing.xs),
              ],
              Flexible(
                // A single word cannot wrap between words, so it would break
                // inside the word. It scales down to fit instead.
                child: label.contains(' ')
                    ? text
                    : FittedBox(fit: BoxFit.scaleDown, child: text),
              ),
              if (icon != null && iconTrailing) ...[
                const SizedBox(width: AppSpacing.xs),
                Icon(icon, size: 20, color: foreground),
              ],
            ],
          );

    // A minimum, not a fixed height, so a two-line label can grow the pill.
    final button = ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: expand ? double.infinity : 0,
        minHeight: height,
      ),
      child: FilledButton(
        onPressed: _inert ? null : onPressed,
        style:
            FilledButton.styleFrom(
              foregroundColor: foreground,
              disabledForegroundColor: foreground,
              // 20 px at the default text size. Large text gets less so a
              // label has room to wrap instead of being cut.
              padding: EdgeInsets.symmetric(
                horizontal: MediaQuery.textScalerOf(context).scale(14) > 16
                    ? AppSpacing.sm
                    : AppSpacing.lg,
                vertical: AppSpacing.xs,
              ),
              minimumSize: const Size(0, height),
              shape: StadiumBorder(
                side: outline == null
                    ? BorderSide.none
                    : BorderSide(color: outline!),
              ),
            ).copyWith(
              // Disabled keeps the same fill: the Opacity below dims the whole
              // control, so a fill-less outlined button fades too.
              backgroundColor: WidgetStateProperty.resolveWith(
                (states) =>
                    states.contains(WidgetState.pressed) ? pressed : background,
              ),
            ),
        child: content,
      ),
    );

    return Semantics(
      button: true,
      enabled: !_inert,
      label: loading ? '$label, loading' : label,
      child: Opacity(
        opacity: onPressed == null && !loading ? disabledOpacity : 1,
        child: button,
      ),
    );
  }
}

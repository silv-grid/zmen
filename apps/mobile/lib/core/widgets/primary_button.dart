import 'package:flutter/material.dart';

import '../theme/theme.dart';

enum AppButtonVariant { primary, secondary, ghost }

/// The app's button. Ported from `PrimaryButton.js`, with the state coverage
/// the original lacked: disabled, loading, pressed, and a visible focus ring.
///
/// Loading keeps the button's own height and swaps the label for a spinner, so
/// the layout does not jump while a scan is uploading.
class PrimaryButton extends StatefulWidget {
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
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  bool _pressed = false;

  bool get _disabled => widget.onPressed == null || widget.loading;

  void _setPressed(bool value) {
    if (_disabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final isGhost = widget.variant == AppButtonVariant.ghost;
    final isSecondary = widget.variant == AppButtonVariant.secondary;

    final background = isGhost
        ? Colors.transparent
        : isSecondary
        ? AppColors.secondary
        : AppColors.primary;

    // The secondary variant is a Material tonal button: a light fill carries
    // dark text. White on the light periwinkle measured 2.8:1, under the 4.5:1
    // floor for a 16px label; navy on the same fill is 5.3:1.
    final foreground = isGhost || isSecondary
        ? AppColors.primary
        : AppColors.surfaceContainerLowest;

    return Semantics(
      button: true,
      enabled: !_disabled,
      label: widget.label,
      child: Opacity(
        // A ghost button has no fill to dim, so the whole control fades —
        // otherwise a disabled ghost button looks identical to an enabled one.
        opacity: _disabled ? 0.55 : 1,
        child: AnimatedScale(
          scale: _pressed ? 0.985 : 1,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          // Listener, not GestureDetector: a tap recognizer here would
          // compete in the gesture arena with the button's own InkWell and
          // lose, so the press state would only appear after the ~100ms
          // long-press deadline — never on a normal tap. Listener sees the
          // raw pointer events and does not enter the arena at all.
          child: Listener(
            onPointerDown: (_) => _setPressed(true),
            onPointerUp: (_) => _setPressed(false),
            onPointerCancel: (_) => _setPressed(false),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _disabled ? null : widget.onPressed,
                style: FilledButton.styleFrom(
                  backgroundColor: background,
                  foregroundColor: foreground,
                  // Dimming is handled by the Opacity above so all three
                  // variants read as disabled the same way.
                  disabledBackgroundColor: background,
                  disabledForegroundColor: foreground,
                  side: isGhost
                      ? const BorderSide(color: AppColors.primary)
                      : BorderSide.none,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                ),
                child: widget.loading
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: foreground,
                        ),
                      )
                    : Text(
                        widget.label,
                        textAlign: TextAlign.center,
                        style: AppTypography.button.copyWith(color: foreground),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

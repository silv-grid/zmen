import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'pill_button.dart';

/// Superseded button styles from before the redesign.
///
/// [secondary] now renders as a `TonalButton` and [ghost] as
/// `PrimaryButton.outlined`. Existing call sites keep compiling; new code
/// should use the named widgets. (Not annotated `@Deprecated` yet: that would
/// light up every call site in `flutter analyze` until the screens migrate.)
enum AppButtonVariant { primary, secondary, ghost }

/// Which brand fill a [PrimaryButton] uses.
enum PrimaryButtonTone {
  /// `primary`: Directions and the default call to action.
  primary,

  /// `primaryAction`: Capture, Call Telehealth and the Test FAB.
  action,
}

/// The app's filled pill button (`docs/DESIGN.md` §3).
///
/// States: default, pressed (fill darkens ~8%), disabled (38% opacity, inert)
/// and loading (spinner replaces the label, same height, inert).
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.tone = PrimaryButtonTone.primary,
    this.loading = false,
    this.expand = true,
    this.variant = AppButtonVariant.primary,
    this.iconTrailing = false,
  }) : _outlined = false,
       _plain = false;

  /// White pill with a `primary` outline and text ("Buy Testing Kit").
  const PrimaryButton.outlined({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  }) : tone = PrimaryButtonTone.primary,
       iconTrailing = false,
       variant = AppButtonVariant.primary,
       _outlined = true,
       _plain = false;

  /// White pill, primary text and icon, no outline (Reports "Find Nearby").
  const PrimaryButton.plain({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  }) : tone = PrimaryButtonTone.primary,
       iconTrailing = false,
       variant = AppButtonVariant.primary,
       _outlined = false,
       _plain = true;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Puts [icon] after the label instead of before it.
  final bool iconTrailing;
  final PrimaryButtonTone tone;
  final bool loading;
  final bool expand;

  /// Legacy styling hook; see [AppButtonVariant].
  final AppButtonVariant variant;
  final bool _outlined;
  final bool _plain;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    // Legacy variants delegate to the widgets that replaced them.
    if (variant == AppButtonVariant.secondary) {
      return PillButton(
        label: label,
        onPressed: onPressed,
        icon: icon,
        loading: loading,
        expand: expand,
        background: scheme.surfaceContainerLow,
        foreground: scheme.primary,
      );
    }

    if (_plain) {
      return PillButton(
        label: label,
        onPressed: onPressed,
        icon: icon,
        loading: loading,
        expand: expand,
        background: scheme.surfaceContainerLowest,
        foreground: scheme.primary,
      );
    }

    if (_outlined || variant == AppButtonVariant.ghost) {
      return PillButton(
        label: label,
        onPressed: onPressed,
        icon: icon,
        loading: loading,
        expand: expand,
        background: scheme.surfaceContainerLowest,
        foreground: scheme.primary,
        outline: scheme.primary,
      );
    }

    return PillButton(
      label: label,
      onPressed: onPressed,
      icon: icon,
      iconTrailing: iconTrailing,
      loading: loading,
      expand: expand,
      background: tone == PrimaryButtonTone.action
          ? context.zmen.primaryAction
          : scheme.primary,
      foreground: scheme.onPrimary,
    );
  }
}

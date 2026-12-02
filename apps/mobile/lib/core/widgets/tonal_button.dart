import 'package:flutter/material.dart';

import 'pill_button.dart';

/// `surfaceContainerLow` fill with `primary` text ("Call", "Card Guide Help").
/// Same states as `PrimaryButton`.
class TonalButton extends StatelessWidget {
  const TonalButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
}

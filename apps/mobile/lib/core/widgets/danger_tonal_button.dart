import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'pill_button.dart';

/// `errorSoft` fill with `error` text (Log Out). Same states as
/// `PrimaryButton`.
class DangerTonalButton extends StatelessWidget {
  const DangerTonalButton({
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
    return PillButton(
      label: label,
      onPressed: onPressed,
      icon: icon,
      loading: loading,
      expand: expand,
      background: context.zmen.errorSoft,
      foreground: Theme.of(context).colorScheme.error,
    );
  }
}

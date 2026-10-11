import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Back affordance for a page header.
///
/// Renders nothing when the enclosing navigator has nothing to pop — the
/// pages that are navigation-bar roots are also pushed from elsewhere, and a
/// dead back arrow at a tab root is worse than no arrow.
///
/// Keeps a 48x48 hit area. Flutter's `IconButton` with zeroed constraints
/// collapses to the 24px glyph, which is under every platform's minimum
/// target size.
class PageBackButton extends StatelessWidget {
  const PageBackButton({
    super.key,
    this.onPressed,
    this.icon = Icons.arrow_back,
  });

  final VoidCallback? onPressed;

  /// Arrow by default; a chevron on screens whose design shows one.
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    if (onPressed == null && !Navigator.of(context).canPop()) {
      return const SizedBox.shrink();
    }

    return _HeaderIconButton(
      icon: icon,
      tooltip: 'Back',
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
    );
  }
}

/// Icon action sized for touch, used across page headers.
class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, color: AppColors.onSurface),
        ),
      ),
    );
  }
}

/// Public counterpart of the header icon button, for actions other than back
/// (the exit affordance in the test flow, for instance).
class HeaderIconButton extends StatelessWidget {
  const HeaderIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) =>
      _HeaderIconButton(icon: icon, tooltip: tooltip, onPressed: onPressed);
}

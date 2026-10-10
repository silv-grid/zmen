import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'icon_circle.dart';

/// IconCircle + title + subtitle, ending in a chevron (navigation) or a
/// switch (toggle). Minimum height 56.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.tone = IconCircleTone.tonal,
    this.onTap,
  }) : value = null,
       onChanged = null;

  const SettingsRow.toggle({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.tone = IconCircleTone.tonal,
    required bool this.value,
    required this.onChanged,
  }) : onTap = null;

  final IconData icon;
  final String title;
  final String? subtitle;
  final IconCircleTone tone;
  final VoidCallback? onTap;
  final bool? value;
  final ValueChanged<bool>? onChanged;

  bool get _isToggle => value != null;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            IconCircle(icon: icon, tone: tone),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.body.copyWith(
                      fontFamily: AppTypography.headingFamily,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null)
                    Text(subtitle!, style: AppTypography.caption),
                ],
              ),
            ),
            if (_isToggle)
              Switch(value: value!, onChanged: onChanged)
            else
              Icon(
                Icons.chevron_right,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );

    if (_isToggle) {
      return Semantics(container: true, label: title, child: row);
    }
    return Semantics(
      button: onTap != null,
      label: subtitle == null ? title : '$title, $subtitle',
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(onTap: onTap, child: row),
    );
  }
}

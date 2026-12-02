import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Tag chip colourways.
enum ChipTone {
  /// `surfaceContainer`.
  neutral,

  /// `error` fill, white text (Critical).
  critical,

  /// `primaryContainer`: TODAY, "3 found", PRE-TEST PROTOCOL.
  primary,

  /// `secondaryContainer`: the distance chip.
  secondary,
}

/// Filter chip (selectable) and tag chip (read-only) from
/// `docs/DESIGN.md` §3. Named `AppChip` to stay clear of Material's `Chip`.
class AppChip extends StatelessWidget {
  /// Selected = `primary` fill, white text, check icon. Unselected =
  /// `surfaceContainer`. A 32 dp pill inside a 48 dp hit area.
  const AppChip.filter({
    super.key,
    required this.label,
    required bool this.selected,
    this.onSelected,
  }) : tone = ChipTone.neutral,
       icon = null;

  /// Small non-interactive chip.
  const AppChip.tag({
    super.key,
    required this.label,
    this.tone = ChipTone.neutral,
    this.icon,
  }) : selected = null,
       onSelected = null;

  final String label;
  final ChipTone tone;

  /// Optional leading icon (tag chips only), tinted like the label.
  final IconData? icon;
  final bool? selected;
  final ValueChanged<bool>? onSelected;

  bool get _isFilter => selected != null;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isSelected = selected ?? false;

    final (background, foreground) = _isFilter
        ? (
            isSelected ? scheme.primary : scheme.surfaceContainer,
            isSelected ? scheme.onPrimary : scheme.onSurface,
          )
        : switch (tone) {
            ChipTone.neutral => (scheme.surfaceContainer, scheme.onSurface),
            ChipTone.critical => (scheme.error, scheme.onError),
            ChipTone.primary => (
              scheme.primaryContainer,
              scheme.onPrimaryContainer,
            ),
            ChipTone.secondary => (scheme.secondaryContainer, scheme.secondary),
          };

    final pill = DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: _isFilter ? AppSpacing.md : AppSpacing.xs,
          vertical: _isFilter ? 0 : 3,
        ),
        child: SizedBox(
          // Filter chips are 32 dp tall in ui/others/Find a Hospital.png.
          height: _isFilter ? 32 : null,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isSelected) ...[
                Icon(Icons.check, size: 16, color: foreground),
                const SizedBox(width: AppSpacing.xxs),
              ],
              if (icon != null) ...[
                Icon(icon, size: 14, color: foreground),
                const SizedBox(width: AppSpacing.xxs),
              ],
              Flexible(
                child: Text(
                  label,
                  style: AppTypography.button.copyWith(
                    fontSize: _isFilter ? 13 : 11,
                    color: foreground,
                    // The PNG: medium when selected, regular otherwise.
                    fontWeight: _isFilter
                        ? (isSelected ? FontWeight.w500 : FontWeight.w400)
                        : FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (!_isFilter) return pill;

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      onTap: onSelected == null ? null : () => onSelected!(!isSelected),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onSelected == null ? null : () => onSelected!(!isSelected),
        child: SizedBox(height: 48, child: Center(child: pill)),
      ),
    );
  }
}

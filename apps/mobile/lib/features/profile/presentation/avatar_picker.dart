import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import 'avatar_characters.dart';

/// What the picker returned. Dismissing the sheet returns null instead, so
/// "keep what I had" and "use initials" (an [AvatarChoice] with a null [id])
/// stay apart.
class AvatarChoice {
  const AvatarChoice(this.id);

  final String? id;
}

/// Opens the avatar grid as a bottom sheet. [selectedId] marks the current
/// character. Nothing is saved here; the caller keeps the choice until Save.
Future<AvatarChoice?> showAvatarPicker(
  BuildContext context, {
  required String? selectedId,
}) {
  return showModalBottomSheet<AvatarChoice>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppSpacing.radiusCard),
      ),
    ),
    builder: (_) =>
        _AvatarPickerSheet(selectedId: avatarCharacterFor(selectedId)?.id),
  );
}

class _AvatarPickerSheet extends StatelessWidget {
  const _AvatarPickerSheet({required this.selectedId});

  final String? selectedId;

  static const _gap = AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.pageGutter,
          0,
          AppSpacing.pageGutter,
          AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Choose avatar', style: AppTypography.titleSmall),
            const SizedBox(height: AppSpacing.md),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 340 ? 4 : 3;
                final tile =
                    (constraints.maxWidth - _gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: _gap,
                  runSpacing: _gap,
                  children: [
                    for (final c in kAvatarCharacters)
                      SizedBox(
                        width: tile,
                        child: _AvatarTile(
                          character: c,
                          selected: c.id == selectedId,
                          onTap: () =>
                              Navigator.of(context).pop(AvatarChoice(c.id)),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            Center(
              child: TextButton(
                onPressed: () =>
                    Navigator.of(context).pop(const AvatarChoice(null)),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.onSurfaceVariant,
                  minimumSize: const Size(48, 48),
                  textStyle: AppTypography.button,
                ),
                child: const Text('Use initials'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AvatarTile extends StatelessWidget {
  const _AvatarTile({
    required this.character,
    required this.selected,
    required this.onTap,
  });

  final AvatarCharacter character;
  final bool selected;
  final VoidCallback onTap;

  static const _circle = 56.0;

  @override
  Widget build(BuildContext context) {
    final primary = context.zmen.primaryAction;
    return Semantics(
      label: character.semanticLabel,
      button: true,
      selected: selected,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: _circle + 8,
                height: _circle + 8,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? primary : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: Container(
                  width: _circle,
                  height: _circle,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: character.background,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    character.icon,
                    size: 28,
                    color: character.foreground,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                character.label,
                style: AppTypography.caption.copyWith(
                  color: AppColors.onSurface,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

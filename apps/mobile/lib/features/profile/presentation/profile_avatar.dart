import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import 'avatar_characters.dart';

/// The round profile avatar shared by Home, Settings and Edit Profile: the
/// chosen character, else [initials] on the soft primary tint, else a person
/// icon. An unknown [avatarId] counts as none.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.initials,
    this.avatarId,
    this.size = 60,
  });

  final String? initials;
  final String? avatarId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final character = avatarCharacterFor(avatarId);
    if (character != null) {
      return Semantics(
        label: character.semanticLabel,
        image: true,
        excludeSemantics: true,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: character.background,
            shape: BoxShape.circle,
          ),
          child: Icon(
            character.icon,
            size: (size * 0.5).roundToDouble(),
            color: character.foreground,
          ),
        ),
      );
    }
    const color = AppColors.onSurface;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.zmen.primarySoft,
        shape: BoxShape.circle,
      ),
      child: initials == null
          ? Icon(
              Icons.person_outline,
              size: (size * 0.47).roundToDouble(),
              color: color,
            )
          : Text(
              initials!,
              style: AppTypography.titleSmall.copyWith(
                fontSize: (size * 0.37).roundToDouble(),
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
    );
  }
}

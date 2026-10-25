import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../data/models/user_profile.dart';

/// One pickable profile character: a Material icon on a themed circle.
///
/// [label] is the spoken name ("Fox avatar") and the picker caption.
class AvatarCharacter {
  const AvatarCharacter({
    required this.id,
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
  });

  final String id;
  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;

  String get semanticLabel => '$label avatar';
}

/// The only place a stored avatar id maps to its look. One entry per id in
/// [kAvatarIds], in the same order. Every pair keeps at least 4.5:1 contrast
/// (checked in test/ele117_avatar_test.dart).
const List<AvatarCharacter> kAvatarCharacters = [
  AvatarCharacter(
    id: 'char-01',
    label: 'Paw',
    icon: Icons.pets,
    background: AppColors.tertiaryContainer,
    foreground: AppColors.tertiary,
  ),
  AvatarCharacter(
    id: 'char-02',
    label: 'Bunny',
    icon: Icons.cruelty_free,
    background: AppColors.surfaceContainerHigh,
    foreground: AppColors.onSurface,
  ),
  AvatarCharacter(
    id: 'char-03',
    label: 'Flower',
    icon: Icons.local_florist,
    background: AppColors.tertiaryContainerSoft,
    foreground: AppColors.tertiary,
  ),
  AvatarCharacter(
    id: 'char-04',
    label: 'Cloud',
    icon: Icons.cloud,
    background: AppColors.secondary,
    foreground: AppColors.onPrimary,
  ),
  AvatarCharacter(
    id: 'char-05',
    label: 'Rocket',
    icon: Icons.rocket_launch,
    background: AppColors.primaryContainer,
    foreground: AppColors.onPrimaryContainer,
  ),
  AvatarCharacter(
    id: 'char-06',
    label: 'Dash',
    icon: Icons.flutter_dash,
    background: AppColors.secondaryContainer,
    foreground: AppColors.secondary,
  ),
  AvatarCharacter(
    id: 'char-07',
    label: 'Tree',
    icon: Icons.park,
    background: AppColors.primary,
    foreground: AppColors.onPrimary,
  ),
  AvatarCharacter(
    id: 'char-08',
    label: 'Sun',
    icon: Icons.wb_sunny,
    background: AppColors.tertiary,
    foreground: AppColors.onPrimary,
  ),
  AvatarCharacter(
    id: 'char-09',
    label: 'Moon',
    icon: Icons.bedtime,
    background: AppColors.chartPh,
    foreground: AppColors.onPrimary,
  ),
  AvatarCharacter(
    id: 'char-10',
    label: 'Star',
    icon: Icons.star,
    background: AppColors.errorContainer,
    foreground: AppColors.onSurface,
  ),
  AvatarCharacter(
    id: 'char-11',
    label: 'Heart',
    icon: Icons.favorite,
    background: AppColors.errorSoft,
    foreground: AppColors.onErrorContainer,
  ),
  AvatarCharacter(
    id: 'char-12',
    label: 'Leaf',
    icon: Icons.eco,
    background: AppColors.primaryAction,
    foreground: AppColors.onPrimary,
  ),
];

/// The character for a stored id, or null for a missing or unknown one (the
/// caller then shows the initials).
AvatarCharacter? avatarCharacterFor(String? id) {
  final known = parseAvatarId(id);
  if (known == null) return null;
  for (final c in kAvatarCharacters) {
    if (c.id == known) return c;
  }
  return null;
}

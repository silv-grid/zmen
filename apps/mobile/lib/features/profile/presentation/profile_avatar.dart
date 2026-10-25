import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';

/// The round profile avatar shared by Home and Settings: [initials] on the soft
/// primary tint, or a person icon when there are none.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.initials, this.size = 60});

  final String? initials;
  final double size;

  @override
  Widget build(BuildContext context) {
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

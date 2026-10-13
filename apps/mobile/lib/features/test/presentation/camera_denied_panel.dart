import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';

/// Shown inside the camera viewport when camera access is denied
/// (DESIGN.md §5): an explanation and a gallery fallback. Shared by the
/// capture phases.
class CameraDeniedPanel extends StatelessWidget {
  const CameraDeniedPanel({
    super.key,
    required this.message,
    required this.onChooseGallery,
  });

  final String message;
  final VoidCallback onChooseGallery;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.no_photography_outlined,
            size: 40,
            color: Colors.white70,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTypography.body.copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: 'Choose from gallery',
            icon: Icons.photo_library_outlined,
            tone: PrimaryButtonTone.action,
            expand: false,
            onPressed: onChooseGallery,
          ),
        ],
      ),
    );
  }
}

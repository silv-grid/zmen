import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';

/// Shown inside the camera viewport when camera access is denied
/// (DESIGN.md §5): an explanation that points at the Gallery button in the action row
/// (ELE-96). Shared by the
/// capture phases.
class CameraDeniedPanel extends StatelessWidget {
  const CameraDeniedPanel({super.key, required this.message});

  final String message;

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
        ],
      ),
    );
  }
}

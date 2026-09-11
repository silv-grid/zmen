import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Header shared by the three test phases: a progress bar pinned to the top,
/// a back arrow and an exit affordance, then the phase label and title —
/// matching `B_PhTestPage` / `D_SemenIpTestPage` / `F_ViscosityTestPage`.
class PhaseHeader extends StatelessWidget {
  const PhaseHeader({
    super.key,
    required this.progress,
    required this.phaseLabel,
    required this.title,
    this.onExit,
  });

  /// 0.0-1.0 across the whole test flow.
  final double progress;
  final String phaseLabel;
  final String title;
  final VoidCallback? onExit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 4,
            backgroundColor: AppColors.secondary.withValues(alpha: 0.3),
            valueColor: const AlwaysStoppedAnimation(AppColors.primary),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back, color: AppColors.primary),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
            IconButton(
              onPressed:
                  onExit ??
                  () => Navigator.of(context).popUntil((r) => r.isFirst),
              icon: const Icon(Icons.exit_to_app, color: AppColors.primary),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: Column(
            children: [
              Text(
                phaseLabel.toUpperCase(),
                style: AppTypography.caption.copyWith(
                  color: AppColors.secondary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(title, style: AppTypography.heading),
            ],
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'page_back_button.dart';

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
        Semantics(
          label: 'Test progress',
          value: '${(progress * 100).round()} percent',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            // Tweened rather than set: each phase is a separate route, so
            // without this the bar cuts from a third to two thirds and the
            // progress it is reporting is never actually seen to happen.
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: AppMotion.scale(context, AppMotion.transition),
              curve: AppMotion.decelerate,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 4,
                backgroundColor: AppColors.secondary.withValues(alpha: 0.3),
                valueColor: const AlwaysStoppedAnimation(AppColors.primary),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const PageBackButton(),
            HeaderIconButton(
              icon: Icons.close,
              tooltip: 'Exit test',
              onPressed: () => confirmExitTest(context, onExit: onExit),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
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
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppTypography.heading,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Leaving mid-test discards the scans already taken, so it asks first.
/// Confirming runs [onExit], or pops back to the first route by default.
Future<void> confirmExitTest(
  BuildContext context, {
  VoidCallback? onExit,
}) async {
  final navigator = Navigator.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.surfaceContainerLowest,
      title: const Text('Exit the test?'),
      content: const Text(
        'Your progress in this test will be discarded. The scans you have '
        'already taken will not be saved.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Keep testing'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          child: const Text('Exit'),
        ),
      ],
    ),
  );

  if (confirmed ?? false) {
    (onExit ?? () => navigator.popUntil((route) => route.isFirst))();
  }
}

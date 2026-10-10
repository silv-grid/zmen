import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Segmented progress for the test flow: done = `primary`, todo =
/// `surfaceContainerHigh`. Segments animate when a phase completes; reduced
/// motion cuts instantly.
class PhaseProgress extends StatelessWidget {
  const PhaseProgress({super.key, required this.done, this.total = 3});

  /// Completed segments, 0..[total].
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      label: 'Step $done of $total',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < total; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: AnimatedContainer(
                key: ValueKey('phase-segment-$i'),
                duration: AppMotion.scale(context, AppMotion.state),
                curve: AppMotion.decelerate,
                height: 4,
                decoration: BoxDecoration(
                  color: i < done
                      ? scheme.primary
                      : scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

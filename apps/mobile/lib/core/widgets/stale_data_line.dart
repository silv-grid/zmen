import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// A small in-page line for "earlier data is on screen but the last refresh
/// failed" (ELE-107). It is the persistent recovery next to the dismissible
/// notice: it stays until a good snapshot arrives, so dismissing the notice
/// never leaves the user without a Retry.
///
/// [busy] swaps the label for a spinner at the same size and ignores taps,
/// with the same "<label>, loading" semantics as the pill buttons (ELE-93).
class StaleDataLine extends StatelessWidget {
  const StaleDataLine({super.key, required this.onRetry, this.busy = false});

  final VoidCallback onRetry;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final style = AppTypography.button.copyWith(fontSize: 13, color: primary);
    // Full width so the line centres in a start-aligned column too.
    return SizedBox(
      key: const Key('stale-data-line'),
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text("Couldn't refresh.", style: AppTypography.caption),
          Semantics(
            container: true,
            button: true,
            enabled: !busy,
            label: busy ? 'Retry, loading' : 'Retry',
            excludeSemantics: true,
            onTap: busy ? null : onRetry,
            child: TextButton(
              key: const Key('stale-data-retry'),
              onPressed: busy ? null : onRetry,
              style: TextButton.styleFrom(
                foregroundColor: primary,
                disabledForegroundColor: primary,
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              ),
              // The label keeps its space under the spinner so the line does not
              // change width when a retry starts.
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Opacity(
                    opacity: busy ? 0 : 1,
                    child: Text('Retry', style: style),
                  ),
                  if (busy)
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: primary,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/facility_repository.dart';

/// Title and body for each [FacilityErrorKind] (contract §3, `DESIGN.md` §5).
(String, String) facilityErrorCopy(FacilityErrorKind kind) => switch (kind) {
  FacilityErrorKind.network => (
    "You're offline",
    'Check your connection and try again.',
  ),
  FacilityErrorKind.timeout => (
    'Taking too long',
    'The facility search timed out.',
  ),
  FacilityErrorKind.rateLimited => (
    'Busy, try again in a minute',
    'The facility service is busy.',
  ),
  FacilityErrorKind.serverError || FacilityErrorKind.badResponse => (
    "Couldn't load facilities",
    'Something went wrong. Please try again.',
  ),
};

/// One-line text for the notice shown when a search fails while earlier
/// results stay on screen.
String facilityErrorNotice(FacilityErrorKind kind) => switch (kind) {
  FacilityErrorKind.network => "You're offline. Check your connection.",
  FacilityErrorKind.timeout => 'The facility search timed out.',
  FacilityErrorKind.rateLimited =>
    'The facility service is busy. Try again in a minute.',
  FacilityErrorKind.serverError ||
  FacilityErrorKind.badResponse => "Couldn't load facilities.",
};

/// Inline error card with Retry, for a search that has no results to keep.
class FacilityErrorCard extends StatelessWidget {
  const FacilityErrorCard({
    super.key,
    required this.kind,
    required this.onRetry,
    this.retrying = false,
  });

  final FacilityErrorKind kind;
  final VoidCallback onRetry;

  /// A retry is running: the card stays and Retry shows a spinner.
  final bool retrying;

  @override
  Widget build(BuildContext context) {
    final (title, body) = facilityErrorCopy(kind);
    return _StateCard(
      cardKey: const Key('facility-error-card'),
      icon: kind == FacilityErrorKind.network
          ? Icons.wifi_off_outlined
          : Icons.error_outline,
      tone: IconCircleTone.danger,
      title: title,
      body: body,
      actions: [
        PrimaryButton(label: 'Retry', onPressed: onRetry, loading: retrying),
      ],
    );
  }
}

/// No results. [filtered] is true when facilities were loaded but the chip or
/// the search hides them all; false when the query itself found nothing.
class FacilityEmptyCard extends StatelessWidget {
  const FacilityEmptyCard({
    super.key,
    required this.filtered,
    required this.radiusKm,
    required this.onShowAll,
    required this.onExpand,
  });

  final bool filtered;
  final int radiusKm;

  /// Resets the chip and the search. Only offered when [filtered].
  final VoidCallback onShowAll;

  /// Null once the radius is already at its widest.
  final VoidCallback? onExpand;

  @override
  Widget build(BuildContext context) {
    final expand = onExpand;
    return _StateCard(
      cardKey: const Key('facility-empty-card'),
      icon: Icons.search_off_outlined,
      tone: IconCircleTone.tonal,
      title: filtered
          ? 'No matching facilities within $radiusKm km'
          : 'No facilities found within $radiusKm km',
      body: filtered
          ? 'Try another facility type or clear your search.'
          : 'Try a wider search or move the map.',
      actions: [
        if (filtered)
          PrimaryButton(label: 'Show all nearby', onPressed: onShowAll),
        if (expand != null)
          filtered
              ? TonalButton(label: 'Expand to 30 km', onPressed: expand)
              : PrimaryButton(label: 'Expand to 30 km', onPressed: expand),
      ],
    );
  }
}

class _StateCard extends StatelessWidget {
  const _StateCard({
    required this.cardKey,
    required this.icon,
    required this.tone,
    required this.title,
    required this.body,
    required this.actions,
  });

  final Key cardKey;
  final IconData icon;
  final IconCircleTone tone;
  final String title;
  final String body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: cardKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconCircle(icon: icon, tone: tone),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            style: AppTypography.titleSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(body, style: AppTypography.caption, textAlign: TextAlign.center),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.xs),
              actions[i],
            ],
          ],
        ],
      ),
    );
  }
}

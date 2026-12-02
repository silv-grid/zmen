import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import 'facility_list.dart';
import 'location_gate.dart';

const _facilitiesLabel = 'Loading nearby facilities';

/// Pill-button height in the loaded cards (`PillButton.height`).
const double _buttonHeight = 52;

/// The public map server can take most of a minute, so a facility load says
/// so (ELE-102). Shown by the page above the skeleton, only while loading; it
/// sits outside the skeleton, which keeps its single semantics label and its
/// height.
class FacilityLoadingHint extends StatelessWidget {
  const FacilityLoadingHint({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(
        'Finding nearby care. This can take up to a minute.',
        key: const Key('facility-loading-hint'),
        textAlign: TextAlign.center,
        style: AppTypography.caption.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// The loaded [HospitalCard] drawn as placeholder shapes, same tokens and
/// line heights. Wrap in a [Shimmer].
class FacilityCardSkeleton extends StatelessWidget {
  const FacilityCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SkeletonCircle(size: 48),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonText(style: AppTypography.titleSmall, width: 180),
                    const SizedBox(height: AppSpacing.xxs),
                    SkeletonText(style: AppTypography.caption, width: 120),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          const Row(
            children: [
              Expanded(
                child: SkeletonBox(
                  height: _buttonHeight,
                  radius: _buttonHeight / 2,
                ),
              ),
              SizedBox(width: AppSpacing.sm),
              Expanded(
                child: SkeletonBox(
                  height: _buttonHeight,
                  radius: _buttonHeight / 2,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The map card of Find a Hospital as a placeholder block. Wrap in a
/// [Shimmer].
class MapCardSkeleton extends StatelessWidget {
  const MapCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: kLocationCardHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          // On the page background, so a step darker than the card shapes.
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        ),
      ),
    );
  }
}

/// The list header drawn as shapes. An invisible real [FacilityListHeader]
/// sets the height, so the skeleton wraps at the same widths and text scales
/// as the loaded header and nothing moves when the list arrives.
class _HeaderSkeleton extends StatelessWidget {
  const _HeaderSkeleton();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const ExcludeSemantics(
          child: Opacity(opacity: 0, child: FacilityListHeader(count: 3)),
        ),
        Positioned.fill(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonText(
                style: AppTypography.headingMedium.copyWith(fontSize: 20),
                width: 150,
                strong: true,
              ),
              const Spacer(),
              SkeletonText(
                style: AppTypography.caption,
                width: 100,
                strong: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The "Nearby Centers" header and the cards under it.
List<Widget> _cardSkeletons() => [
  const _HeaderSkeleton(),
  const SizedBox(height: AppSpacing.md),
  for (var i = 0; i < 3; i++) ...[
    if (i > 0) const SizedBox(height: AppSpacing.cardGap),
    const FacilityCardSkeleton(),
  ],
];

/// The list header and three facility cards while a search runs and nothing is showing.
class FacilityListSkeleton extends StatelessWidget {
  const FacilityListSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      key: const Key('facility-list-skeleton'),
      semanticsLabel: _facilitiesLabel,
      child: Column(children: _cardSkeletons()),
    );
  }
}

/// Find a Hospital while the first location check runs: the map card and the
/// facility cards below it, so nothing moves when the list loads.
class FindHospitalSkeleton extends StatelessWidget {
  const FindHospitalSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      semanticsLabel: _facilitiesLabel,
      child: Column(
        children: [
          const MapCardSkeleton(),
          const SizedBox(height: AppSpacing.sectionGap),
          ..._cardSkeletons(),
        ],
      ),
    );
  }
}

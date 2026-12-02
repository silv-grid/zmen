import 'package:flutter/material.dart';

import '../../../core/services/facility_actions.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/facility.dart';
import 'facility_map_card.dart';

/// The "Nearby Centers" list under the map: header with the count chip and the
/// sort label, one [HospitalCard] per facility, then the footer note.
///
/// Draws the [facilities] it is given, the same list the map draws markers
/// from, so the two cannot disagree. [cardKeys] lets the page scroll a card
/// into view when its marker is tapped.
class FacilityList extends StatelessWidget {
  const FacilityList({
    super.key,
    required this.facilities,
    required this.selectedId,
    required this.cardKeys,
    required this.onSelect,
    required this.onCall,
    required this.onDirections,
  });

  final List<Facility> facilities;
  final String? selectedId;
  final Map<String, GlobalKey> cardKeys;
  final ValueChanged<Facility> onSelect;
  final ValueChanged<Facility> onCall;
  final ValueChanged<Facility> onDirections;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FacilityListHeader(count: facilities.length),
        const SizedBox(height: AppSpacing.md),
        for (final f in facilities) ...[
          KeyedSubtree(
            key: Key('facility-card-${f.id}'),
            child: _SelectableCard(
              key: cardKeys.putIfAbsent(f.id, GlobalKey.new),
              selected: f.id == selectedId,
              child: HospitalCard(
                name: f.name,
                distanceLabel: facilityDistanceLabel(f),
                categoryLabel: facilityTypeLabel(f.type),
                typeIcon: facilityTypeIcon(f.type),
                phone: telUri(f.phone) == null ? null : f.phone,
                onCall: telUri(f.phone) == null ? null : () => onCall(f),
                onDirections: () => onDirections(f),
                onTap: () => onSelect(f),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.cardGap),
        ],
        const SizedBox(height: AppSpacing.xxs),
        const InfoNote(
          // Deliberate deviation from the PNG (D4): nothing is verified and
          // there is no network coverage data.
          text:
              'Facility listings come from OpenStreetMap and may be '
              'incomplete. Always confirm details with the facility. '
              'Screening support only, not a diagnosis.',
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}

/// Title row of the facility list: "Nearby Centers", the count chip, sort note.
class FacilityListHeader extends StatelessWidget {
  const FacilityListHeader({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // The PNG says "Verified Centers"; nothing is verified (D4).
    final title = Flexible(
      child: Text(
        'Nearby Centers',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.headingMedium.copyWith(fontSize: 20),
      ),
    );
    final chip = DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: 2,
        ),
        child: Text(
          '$count found',
          style: AppTypography.caption.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: scheme.primary,
          ),
        ),
      ),
    );
    // Static: the list is always sorted by distance (contract §3).
    final sorted = Text(
      'Sorted by distance',
      style: AppTypography.caption.copyWith(
        color: scheme.primary,
        fontWeight: FontWeight.w600,
      ),
    );
    final titleRow = Row(
      children: [
        title,
        const SizedBox(width: AppSpacing.sm),
        chip,
      ],
    );
    // At the default text size all three share one row. A larger size would
    // squeeze the title into a few characters, so the caption drops below it.
    if (MediaQuery.textScalerOf(context).scale(20) > 23) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleRow,
          const SizedBox(height: AppSpacing.xxs),
          sorted,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: titleRow),
        sorted,
      ],
    );
  }
}

/// A card with a primary outline drawn over it while it is selected.
class _SelectableCard extends StatelessWidget {
  const _SelectableCard({
    super.key,
    required this.selected,
    required this.child,
  });

  final bool selected;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!selected) return child;
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              key: const Key('facility-card-selected'),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                border: Border.all(
                  color: Theme.of(context).colorScheme.primary,
                  width: 2,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

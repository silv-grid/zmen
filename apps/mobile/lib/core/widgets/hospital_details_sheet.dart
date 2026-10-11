import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'app_chip.dart';
import 'icon_circle.dart';
import 'primary_button.dart';
import 'tonal_button.dart';

/// Bottom sheet for a selected facility (assumed design, no PNG): name,
/// category, address, distance, Call and Directions.
class HospitalDetailsSheet extends StatelessWidget {
  const HospitalDetailsSheet({
    super.key,
    required this.name,
    required this.categoryLabel,
    required this.distanceLabel,
    required this.typeIcon,
    this.address,
    this.onCall,
    this.onDirections,
  });

  final String name;
  final String categoryLabel;
  final String distanceLabel;
  final IconData typeIcon;
  final String? address;

  /// Null hides Call (the facility has no phone number) and Directions takes
  /// the full width. Pass this only when the facility's phone is non-null.
  final VoidCallback? onCall;
  final VoidCallback? onDirections;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.pageGutter,
          AppSpacing.xxs,
          AppSpacing.pageGutter,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconCircle(icon: typeIcon, size: 48),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: AppTypography.titleSmall),
                      Text(categoryLabel, style: AppTypography.caption),
                    ],
                  ),
                ),
                AppChip.tag(label: distanceLabel, tone: ChipTone.secondary),
              ],
            ),
            if (address != null) ...[
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 18,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(child: Text(address!, style: AppTypography.body)),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                if (onCall != null) ...[
                  Expanded(
                    child: TonalButton(
                      label: 'Call',
                      icon: Icons.call_outlined,
                      onPressed: onCall,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Expanded(
                  child: PrimaryButton(
                    label: 'Directions',
                    icon: Icons.directions_outlined,
                    onPressed: onDirections,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens [HospitalDetailsSheet] as a modal bottom sheet.
Future<void> showHospitalDetailsSheet(
  BuildContext context, {
  required String name,
  required String categoryLabel,
  required String distanceLabel,
  required IconData typeIcon,
  String? address,
  VoidCallback? onCall,
  VoidCallback? onDirections,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppSpacing.radiusCard),
      ),
    ),
    builder: (_) => HospitalDetailsSheet(
      name: name,
      categoryLabel: categoryLabel,
      distanceLabel: distanceLabel,
      typeIcon: typeIcon,
      address: address,
      onCall: onCall,
      onDirections: onDirections,
    ),
  );
}

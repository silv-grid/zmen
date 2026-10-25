import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'app_card.dart';
import 'icon_circle.dart';
import 'pill_button.dart';
import 'primary_button.dart';
import 'tonal_button.dart';

/// A facility in the "Nearby Centers" list: type icon, name, distance and
/// category, then Call (tonal) and Directions (filled).
///
/// Takes plain fields, not a data model: the facility contract belongs to the
/// data layer, and the screen maps its model onto this.
class HospitalCard extends StatelessWidget {
  const HospitalCard({
    super.key,
    required this.name,
    required this.distanceLabel,
    required this.categoryLabel,
    required this.typeIcon,
    this.phone,
    this.onCall,
    this.onDirections,
    this.onTap,
  });

  final String name;
  final String distanceLabel;
  final String categoryLabel;
  final IconData typeIcon;

  /// Without a phone number the Call button is hidden and Directions takes
  /// the full width (hospitals contract section 6). Pass [onCall] only when
  /// [phone] is non-null.
  final String? phone;
  final VoidCallback? onCall;
  final VoidCallback? onDirections;

  /// Tapping the card body (select on the map, open the details sheet).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return AppCard(
      onTap: onTap,
      child: Column(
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
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 2),
                        Text(distanceLabel, style: AppTypography.caption),
                        const SizedBox(width: AppSpacing.xs),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: scheme.outlineVariant,
                            shape: BoxShape.circle,
                          ),
                          child: const SizedBox.square(dimension: 4),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            categoryLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.caption,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          LayoutBuilder(
            builder: (context, constraints) {
              final call = phone == null
                  ? null
                  : TonalButton(
                      label: 'Call',
                      icon: Icons.call_outlined,
                      onPressed: onCall,
                    );
              final directions = PrimaryButton(
                label: 'Directions',
                icon: Icons.directions_outlined,
                onPressed: onDirections,
              );
              if (call == null) return directions;

              // Side by side only while both labels fit at their natural
              // size; otherwise stack them rather than shrink a label.
              final half = (constraints.maxWidth - AppSpacing.sm) / 2;
              final fits =
                  PillButton.naturalWidth(context, 'Call', hasIcon: true) <=
                      half &&
                  PillButton.naturalWidth(
                        context,
                        'Directions',
                        hasIcon: true,
                      ) <=
                      half;
              if (!fits) {
                return Column(
                  children: [
                    call,
                    const SizedBox(height: AppSpacing.xs),
                    directions,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: call),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: directions),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

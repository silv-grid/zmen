import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Map pins as plain widgets; the map screen places them (no map package is
/// imported here). User = `primary` dot. Facility = white rounded square with
/// its type icon; selected = `primary` fill with a white icon.
class MapMarker extends StatelessWidget {
  const MapMarker.user({super.key}) : icon = null, selected = false;

  const MapMarker.facility({
    super.key,
    required IconData this.icon,
    this.selected = false,
  });

  final IconData? icon;
  final bool selected;

  bool get _isUser => icon == null;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (_isUser) {
      return Semantics(
        label: 'Your location',
        child: SizedBox.square(
          dimension: 40,
          child: Stack(
            alignment: Alignment.center,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.square(dimension: 40),
              ),
              DecoratedBox(
                key: const ValueKey('map-marker-user'),
                decoration: BoxDecoration(
                  color: scheme.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                ),
                child: const SizedBox.square(dimension: 18),
              ),
            ],
          ),
        ),
      );
    }

    return DecoratedBox(
      key: const ValueKey('map-marker-facility'),
      decoration: BoxDecoration(
        color: selected ? scheme.primary : scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(10),
        boxShadow: AppShadows.card,
      ),
      child: SizedBox.square(
        dimension: 36,
        child: Icon(
          icon,
          size: 20,
          color: selected ? scheme.onPrimary : scheme.primary,
        ),
      ),
    );
  }
}

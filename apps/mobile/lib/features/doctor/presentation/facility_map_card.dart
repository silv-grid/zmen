import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/facility.dart';
import 'location_gate.dart';

/// OpenStreetMap tile policy (contract §6): this exact package name goes into
/// the User-Agent header, and the attribution stays visible.
const String kTileUrlTemplate =
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const String kTileUserAgentPackage = 'health.zmen.zmen_mobile';

const double _openingZoom = 12;

IconData facilityTypeIcon(FacilityType type) => switch (type) {
  FacilityType.hospital => Icons.local_hospital_outlined,
  FacilityType.clinic => Icons.medical_services_outlined,
  FacilityType.doctor => Icons.monitor_heart_outlined,
};

String facilityTypeLabel(FacilityType type) => switch (type) {
  FacilityType.hospital => 'Hospital',
  FacilityType.clinic => 'Clinic',
  FacilityType.doctor => 'Doctor',
};

String facilityDistanceLabel(Facility f) =>
    '${f.distanceKm.toStringAsFixed(1)} km';

/// The embedded OSM map card of Find a Hospital: user and facility markers,
/// the "Location enabled" chip, the recenter button and the OSM attribution.
///
/// Draws the [facilities] it is given and nothing else, so the page decides
/// what is visible (filters, search) and the markers cannot drift from it.
class FacilityMapCard extends StatelessWidget {
  const FacilityMapCard({
    super.key,
    required this.controller,
    required this.position,
    required this.facilities,
    required this.selectedId,
    required this.onSelect,
    required this.onRecenter,
    this.tileProvider,
  });

  final MapController controller;
  final LatLon position;
  final List<Facility> facilities;
  final String? selectedId;
  final ValueChanged<Facility> onSelect;
  final VoidCallback onRecenter;

  /// Tests pass a stub so no tile is ever requested from the network.
  final TileProvider? tileProvider;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final user = LatLng(position.lat, position.lon);

    return ClipRRect(
      key: const Key('facility-map'),
      borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
      child: SizedBox(
        height: kLocationCardHeight,
        child: Stack(
          children: [
            FlutterMap(
              mapController: controller,
              options: MapOptions(
                initialCenter: user,
                initialZoom: _openingZoom,
                backgroundColor: scheme.surfaceContainer,
              ),
              children: [
                TileLayer(
                  urlTemplate: kTileUrlTemplate,
                  userAgentPackageName: kTileUserAgentPackage,
                  tileProvider: tileProvider,
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: user,
                      width: 40,
                      height: 40,
                      child: const MapMarker.user(),
                    ),
                    for (final f in facilities)
                      Marker(
                        point: LatLng(f.lat, f.lon),
                        width: 36,
                        height: 36,
                        child: GestureDetector(
                          key: Key('facility-marker-${f.id}'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onSelect(f),
                          child: MapMarker.facility(
                            icon: facilityTypeIcon(f.type),
                            selected: f.id == selectedId,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const Positioned(left: 12, top: 12, child: _LocationChip()),
            const Positioned(left: 8, bottom: 8, child: _Attribution()),
            Positioned(
              right: 12,
              bottom: 12,
              child: _RecenterButton(onPressed: onRecenter),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocationChip extends StatelessWidget {
  const _LocationChip();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(999),
        boxShadow: AppShadows.card,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 7,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.primary,
                shape: BoxShape.circle,
              ),
              child: const SizedBox.square(dimension: 8),
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              // No geocoder (contract §4), so no city name.
              'Location enabled • Near you',
              style: AppTypography.caption.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecenterButton extends StatelessWidget {
  const _RecenterButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        shape: BoxShape.circle,
        boxShadow: AppShadows.card,
      ),
      child: IconButton(
        tooltip: 'Recenter map',
        onPressed: onPressed,
        icon: Icon(Icons.my_location, color: scheme.primary),
      ),
    );
  }
}

/// OSM tile policy: the credit must be visible, not behind a toggle, so this
/// is a plain label rather than flutter_map's collapsible attribution.
class _Attribution extends StatelessWidget {
  const _Attribution();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Inset and rounded so the card's own corner stays round.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          '© OpenStreetMap contributors',
          style: AppTypography.caption.copyWith(
            fontSize: 10,
            color: scheme.onSurface,
          ),
        ),
      ),
    );
  }
}

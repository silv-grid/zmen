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
    this.onSearchArea,
    this.searching = false,
  });

  final MapController controller;
  final LatLon position;
  final List<Facility> facilities;
  final String? selectedId;
  final ValueChanged<Facility> onSelect;
  final VoidCallback onRecenter;

  /// Tests pass a stub so no tile is ever requested from the network.
  final TileProvider? tileProvider;

  /// Browse mode (no location, contract §4): set, the card shows no user
  /// marker or recenter button, and offers "Search this area" instead.
  final VoidCallback? onSearchArea;
  final bool searching;

  bool get _browse => onSearchArea != null;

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
            Semantics(
              label: 'Map of nearby facilities',
              child: FlutterMap(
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
                      if (!_browse)
                        Marker(
                          point: user,
                          width: 40,
                          height: 40,
                          child: const MapMarker.user(),
                        ),
                      for (final f in facilities)
                        Marker(
                          point: LatLng(f.lat, f.lon),
                          // The pin stays 36 dp, centred on the coordinate; the
                          // 48 dp box around it is its tap target.
                          width: 48,
                          height: 48,
                          child: Semantics(
                            button: true,
                            selected: f.id == selectedId,
                            label: f.name,
                            excludeSemantics: true,
                            onTap: () => onSelect(f),
                            child: GestureDetector(
                              key: Key('facility-marker-${f.id}'),
                              behavior: HitTestBehavior.opaque,
                              onTap: () => onSelect(f),
                              child: Center(
                                child: MapMarker.facility(
                                  icon: facilityTypeIcon(f.type),
                                  selected: f.id == selectedId,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              left: 12,
              top: 12,
              child: _LocationChip(browse: _browse),
            ),
            const Positioned(left: 8, bottom: 8, child: _Attribution()),
            if (_browse)
              Positioned(
                right: 12,
                // The pill sits in a 48 px hit box: 6 px less inset keeps the
                // visible pill where the design has it.
                bottom: 6,
                child: _SearchAreaButton(
                  onPressed: searching ? null : onSearchArea!,
                  searching: searching,
                ),
              )
            else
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
  const _LocationChip({required this.browse});

  final bool browse;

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
              browse
                  ? 'Browsing map • Metro Manila'
                  : 'Location enabled • Near you',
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

class _SearchAreaButton extends StatelessWidget {
  const _SearchAreaButton({required this.onPressed, required this.searching});

  final VoidCallback? onPressed;
  final bool searching;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // The visible pill stays 36 px at the default text size inside a 48 px hit
    // and semantics box (same pattern as the Call pill).
    return InkWell(
      key: const Key('search-this-area'),
      borderRadius: BorderRadius.circular(999),
      onTap: onPressed,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          widthFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(999),
              boxShadow: AppShadows.card,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 9,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (searching)
                    const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Icon(Icons.search, size: 18, color: scheme.primary),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    'Search this area',
                    style: AppTypography.caption.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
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

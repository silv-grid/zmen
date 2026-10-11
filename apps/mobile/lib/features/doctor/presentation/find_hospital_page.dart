import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/repositories/fake_facility_repository.dart';
import '../../../data/services/fake_location_service.dart';
import '../domain/facility.dart';
import '../domain/facility_relevance.dart';
import '../domain/facility_repository.dart';
import '../domain/location_service.dart';
import 'facility_list.dart';
import 'facility_map_card.dart';
import 'location_gate.dart';

/// Find a Hospital (`ui/others/Find a Hospital.png`): search, filter chips,
/// the embedded OSM map and the Nearby Centers list under it. The permission
/// fallbacks, pan-and-search and error states are ELE-52.
class FindHospitalPage extends StatefulWidget {
  const FindHospitalPage({
    super.key,
    this.facilityRepository,
    this.locationService,
    this.tileProvider,
    this.onCall,
    this.onDirections,
  });

  /// Default to the fakes until ELE-54 swaps in the Overpass repository.
  final FacilityRepository? facilityRepository;
  final LocationService? locationService;

  /// Tests pass a stub so no tile is requested from the network.
  final TileProvider? tileProvider;

  /// Wired in ELE-56; until then they do nothing.
  final void Function(Facility facility)? onCall;
  final void Function(Facility facility)? onDirections;

  @override
  State<FindHospitalPage> createState() => _FindHospitalPageState();
}

class _FindHospitalPageState extends State<FindHospitalPage> {
  static const _radiusKm = 15.0;

  late final FacilityRepository _repository =
      widget.facilityRepository ?? FakeFacilityRepository();
  late final LocationService _location =
      widget.locationService ?? FakeLocationService();
  final _map = MapController();
  final _search = TextEditingController();

  LatLon? _fetchedFor;
  LatLon? _position;
  List<Facility> _facilities = const [];
  FacilityFilter _filter = FacilityFilter.allNearby;
  String? _selectedId;
  final _cardKeys = <String, GlobalKey>{};

  @override
  void dispose() {
    _search.dispose();
    _map.dispose();
    super.dispose();
  }

  /// One fetch per location; chips and search never trigger another
  /// (contract §3).
  Future<void> _fetch(LatLon position) async {
    try {
      final found = await _repository.findNearby(
        FacilityQuery(
          lat: position.lat,
          lon: position.lon,
          radiusKm: _radiusKm,
        ),
      );
      if (!mounted) return;
      setState(() {
        _position = position;
        _facilities = found;
      });
    } on FacilityException {
      // Error and Retry states are ELE-52.
      if (!mounted) return;
      setState(() => _position = position);
    }
  }

  List<Facility> get _visible {
    final query = _search.text.trim().toLowerCase();
    return [
      for (final f in _facilities)
        if (matches(f, _filter) &&
            (query.isEmpty || f.name.toLowerCase().contains(query)))
          f,
    ];
  }

  void _recenter() {
    final p = _position;
    if (p == null) return;
    _map.move(LatLng(p.lat, p.lon), _map.camera.zoom);
  }

  /// Filter or search changed: a selected facility that left the list is
  /// deselected, so the selection never points at a hidden marker.
  void _refilter(VoidCallback change) {
    setState(() {
      change();
      if (!_visible.any((f) => f.id == _selectedId)) _selectedId = null;
    });
  }

  /// Card tap: select it and center the map on its marker.
  void _selectCard(Facility f) {
    setState(() => _selectedId = f.id);
    _map.move(LatLng(f.lat, f.lon), _map.camera.zoom);
  }

  /// Marker tap: highlight and scroll to its card, then open the details
  /// sheet. The selection stays after the sheet closes.
  Future<void> _selectMarker(Facility f) async {
    setState(() => _selectedId = f.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final cardContext = _cardKeys[f.id]?.currentContext;
      if (!mounted || cardContext == null) return;
      Scrollable.ensureVisible(
        cardContext,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
    await showHospitalDetailsSheet(
      context,
      name: f.name,
      categoryLabel: facilityTypeLabel(f.type),
      distanceLabel: facilityDistanceLabel(f),
      typeIcon: facilityTypeIcon(f.type),
      address: f.address,
      onCall: f.phone == null ? null : () => widget.onCall?.call(f),
      onDirections: () => widget.onDirections?.call(f),
    );
  }

  Widget _buildMap(BuildContext context, LatLon position) {
    if (_fetchedFor != position) {
      _fetchedFor = position;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fetch(position);
      });
    }
    return FacilityMapCard(
      controller: _map,
      position: position,
      facilities: _visible,
      selectedId: _selectedId,
      onSelect: _selectMarker,
      onRecenter: _recenter,
      tileProvider: widget.tileProvider,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar(title: 'Find A Hospital'),
      // One page scroll. A drag that starts on the map belongs to the map
      // (flutter_map claims it), so the page scrolls from everywhere else.
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageGutter,
              ),
              child: _SearchField(
                controller: _search,
                onChanged: (_) => _refilter(() {}),
                onLocate: _position == null ? null : _recenter,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 48,
              // A plain scroll view, not a ListView, so all four chips exist
              // even while the last one is scrolled out of view.
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.pageGutter,
                ),
                child: Row(
                  children: [
                    for (final (filter, label) in const [
                      (FacilityFilter.allNearby, 'All Nearby'),
                      (FacilityFilter.urology, 'Urology'),
                      (FacilityFilter.generalHospital, 'General Hospital'),
                      (FacilityFilter.fertility, 'Fertility'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.xs),
                        child: AppChip.filter(
                          label: label,
                          selected: _filter == filter,
                          onSelected: (_) => _refilter(() => _filter = filter),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageGutter,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LocationGate(service: _location, grantedBuilder: _buildMap),
                  // Empty, no-results and error states are ELE-52.
                  if (_position != null && _facilities.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sectionGap),
                    FacilityList(
                      facilities: _visible,
                      selectedId: _selectedId,
                      cardKeys: _cardKeys,
                      onSelect: _selectCard,
                      onCall: (f) => widget.onCall?.call(f),
                      onDirections: (f) => widget.onDirections?.call(f),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// White pill search field with a locate-me button, as in the PNG.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onLocate,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback? onLocate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(999),
        boxShadow: AppShadows.card,
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: AppTypography.body,
        decoration: InputDecoration(
          hintText: 'Search facility name...',
          filled: false,
          // The PNG's field is 50 dp tall, a little under the default.
          constraints: const BoxConstraints.tightFor(height: 50),
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          prefixIcon: Icon(Icons.search, color: scheme.onSurfaceVariant),
          suffixIcon: onLocate == null
              ? null
              : IconButton(
                  tooltip: 'Use my location',
                  onPressed: onLocate,
                  icon: Icon(Icons.near_me_outlined, color: scheme.primary),
                ),
        ),
      ),
    );
  }
}

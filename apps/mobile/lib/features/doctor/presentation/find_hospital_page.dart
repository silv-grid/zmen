import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/services/app_services.dart';
import '../../../core/services/facility_actions.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/facility.dart';
import '../domain/facility_relevance.dart';
import '../domain/facility_repository.dart';
import '../domain/location_service.dart';
import 'facility_list.dart';
import 'facility_map_card.dart';
import 'facility_skeletons.dart';
import 'fetch_state_cards.dart';
import 'location_gate.dart';

/// A request to show the Care tab on a given chip. Changing the chip never
/// fetches (contract §3), so honoring it is free.
class CareFilterRequests extends ChangeNotifier {
  FacilityFilter? _filter;

  /// The latest requested chip; a Care page built after the request starts on it.
  FacilityFilter? get filter => _filter;

  void request(FacilityFilter filter) {
    _filter = filter;
    notifyListeners();
  }
}

/// Find a Hospital (`ui/others/Find a Hospital.png`): search, filter chips,
/// the embedded OSM map and the Nearby Centers list under it. Without location
/// the user can browse Metro Manila and "Search this area" (contract §4).
/// It is the Care tab, so the shell keeps its state between visits.
class FindHospitalPage extends StatefulWidget {
  const FindHospitalPage({
    super.key,
    this.facilityRepository,
    this.locationService,
    this.tileProvider,
    this.screeningContext,
    this.onCall,
    this.onDirections,
    this.filterRequests,
  });

  /// Default to the fakes until ELE-54 swaps in the Overpass repository.
  final FacilityRepository? facilityRepository;
  final LocationService? locationService;

  /// Tests pass a stub so no tile is requested from the network.
  final TileProvider? tileProvider;

  /// The result the user came from; picks the starting chip. Null otherwise.
  final ScreeningContext? screeningContext;

  /// Wired in ELE-56; until then they do nothing.
  final void Function(Facility facility)? onCall;
  final void Function(Facility facility)? onDirections;

  /// Entry points that already hold the loaded Care tab (a report's Find
  /// action) ask for a chip here instead of opening a second page (ELE-110).
  final CareFilterRequests? filterRequests;

  @override
  State<FindHospitalPage> createState() => _FindHospitalPageState();
}

class _FindHospitalPageState extends State<FindHospitalPage> {
  static const _defaultRadiusKm = 15.0;
  static const _expandedRadiusKm = 30.0;

  /// Where the map opens in browse mode (contract §4).
  static const _metroManila = (lat: 14.5995, lon: 120.9842);

  late FacilityRepository _repository;
  late LocationService _location;
  bool _servicesResolved = false;
  final _map = MapController();
  final _search = TextEditingController();

  LatLon? _fetchedFor;

  /// The user's fix; null in browse mode.
  LatLon? _position;

  /// Center of the latest query, kept for Retry and Expand. Null before the
  /// first one.
  LatLon? _searchCenter;
  double _radiusKm = _defaultRadiusKm;
  bool _browse = false;
  bool _loading = false;
  FacilityErrorKind? _error;
  int _requestId = 0;
  List<Facility> _facilities = const [];
  late FacilityFilter _filter =
      widget.filterRequests?.filter ??
      defaultFilterFor(widget.screeningContext);
  String? _selectedId;
  final _cardKeys = <String, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    widget.filterRequests?.addListener(_onFilterRequest);
  }

  void _onFilterRequest() {
    final filter = widget.filterRequests?.filter;
    if (filter == null) return;
    _refilter(() {
      _filter = filter;
      _search.clear();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
    if (_servicesResolved) return;
    _servicesResolved = true;
    _repository =
        widget.facilityRepository ?? AppServices.of(context).facilityRepository;
    _location =
        widget.locationService ?? AppServices.of(context).locationService;
  }

  ScaffoldMessengerState? _messenger;

  @override
  void dispose() {
    widget.filterRequests?.removeListener(_onFilterRequest);
    // This page's notice should not linger over the page it returns to.
    hideAppNoticeAfterDispose(_messenger);
    _search.dispose();
    _map.dispose();
    super.dispose();
  }

  /// One fetch per location and radius; chips and search never trigger
  /// another (contract §3). A failure keeps the earlier results on screen
  /// under a notice with Retry (ELE-107); with no results to keep it shows the
  /// error card. [keepError] leaves the error card up, with a busy Retry,
  /// until the result comes in.
  Future<void> _fetch(
    LatLon position, {
    double? radiusKm,
    bool keepError = false,
  }) async {
    final id = ++_requestId;
    hideAppNotice(context);
    setState(() {
      _searchCenter = position;
      if (!_browse) _position = position;
      if (radiusKm != null) _radiusKm = radiusKm;
      _loading = true;
      if (!keepError) _error = null;
    });
    try {
      final found = await _repository.findNearby(
        FacilityQuery(
          lat: position.lat,
          lon: position.lon,
          radiusKm: _radiusKm,
        ),
      );
      if (!mounted || id != _requestId) return;
      setState(() {
        _facilities = found;
        _loading = false;
        _error = null;
      });
    } on FacilityException catch (e) {
      if (!mounted || id != _requestId) return;
      final hasResults = _facilities.isNotEmpty;
      setState(() {
        _error = hasResults ? null : e.kind;
        _loading = false;
      });
      if (hasResults) {
        showAppNotice(
          context,
          facilityErrorNotice(e.kind),
          actionLabel: 'Retry',
          onAction: _retry,
        );
      }
    }
  }

  /// Drops results and state of the previous search when the mode changes.
  void _resetSearch({required bool browse}) {
    _requestId++;
    hideAppNotice(context);
    setState(() {
      _browse = browse;
      _fetchedFor = null;
      _position = null;
      _searchCenter = null;
      _radiusKm = _defaultRadiusKm;
      _facilities = const [];
      _loading = false;
      _error = null;
      _selectedId = null;
    });
  }

  void _retry() {
    final center = _searchCenter;
    if (center != null) _fetch(center, keepError: true);
  }

  void _expand() {
    final center = _searchCenter;
    if (center != null) _fetch(center, radiusKm: _expandedRadiusKm);
  }

  void _searchThisArea() {
    final c = _map.camera.center;
    _fetch((lat: c.latitude, lon: c.longitude), radiusKm: _defaultRadiusKm);
  }

  /// Resets the chip and the search text, no refetch.
  void _showAll() => _refilter(() {
    _filter = FacilityFilter.allNearby;
    _search.clear();
  });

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
  void _call(Facility f) {
    final handler = widget.onCall;
    if (handler != null) return handler(f);
    callFacility(context, f);
  }

  void _directions(Facility f) {
    final handler = widget.onDirections;
    if (handler != null) return handler(f);
    directionsToFacility(context, f);
  }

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
      onCall: telUri(f.phone) == null ? null : () => _call(f),
      onDirections: () => _directions(f),
    );
  }

  Widget _buildBrowseMap() => FacilityMapCard(
    controller: _map,
    position: _metroManila,
    facilities: _visible,
    selectedId: _selectedId,
    onSelect: _selectMarker,
    onRecenter: _recenter,
    onSearchArea: _searchThisArea,
    searching: _loading,
    tileProvider: widget.tileProvider,
  );

  Widget _buildMap(BuildContext context, LatLon position) {
    if (_fetchedFor != position) {
      _fetchedFor = position;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fetch(position, radiusKm: _defaultRadiusKm);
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

  /// Everything under the map: hint, error, skeleton, no-results or the list.
  List<Widget> _resultSections() {
    const gap = SizedBox(height: AppSpacing.sectionGap);
    if (_browse && _searchCenter == null) {
      return [
        gap,
        Text(
          'Move the map, then tap Search this area.',
          style: AppTypography.caption,
          textAlign: TextAlign.center,
        ),
      ];
    }
    if (_searchCenter == null) return const [];
    final visible = _visible;
    return [
      gap,
      if (_error case final kind?)
        FacilityErrorCard(kind: kind, onRetry: _retry, retrying: _loading)
      else if (_loading && _facilities.isEmpty) ...[
        const FacilityLoadingHint(),
        const FacilityListSkeleton(),
      ] else if (!_loading && visible.isEmpty)
        FacilityEmptyCard(
          filtered: _facilities.isNotEmpty,
          radiusKm: _radiusKm.round(),
          onShowAll: _showAll,
          onExpand: _radiusKm < _expandedRadiusKm ? _expand : null,
        ),
      if (visible.isNotEmpty) ...[
        if (_browse) ...[
          Text(
            'Distances are measured from the searched area.',
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        FacilityList(
          facilities: visible,
          selectedId: _selectedId,
          cardKeys: _cardKeys,
          onSelect: _selectCard,
          onCall: _call,
          onDirections: _directions,
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(title: 'Find A Hospital', leading: TopBarLeading.none),
      // One page scroll. A drag that starts on the map belongs to the map
      // (flutter_map claims it), so the page scrolls from everywhere else.
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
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
                  onLocate: _browse
                      ? () => _resetSearch(browse: false)
                      : _position == null
                      ? null
                      : _recenter,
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
                            onSelected: (_) =>
                                _refilter(() => _filter = filter),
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
                    if (_browse)
                      _buildBrowseMap()
                    else
                      LocationGate(
                        service: _location,
                        grantedBuilder: _buildMap,
                        loadingBuilder: (_) => const FindHospitalSkeleton(),
                        onBrowseWithoutLocation: () =>
                            _resetSearch(browse: true),
                      ),
                    ..._resultSections(),
                  ],
                ),
              ),
            ],
          ),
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

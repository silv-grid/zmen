import '../../features/doctor/domain/facility.dart';
import '../../features/doctor/domain/facility_repository.dart';

/// Deterministic [FacilityRepository] for building the map UI and for tests.
/// Contract: docs/contracts/hospitals.md §3.
///
/// It keeps the same guarantees as the real repository: distance is computed
/// from the query center, facilities beyond the radius are dropped, results
/// are sorted by distance, then name, then id, and capped at 100.
///
/// Fixtures are fictional and must never be shown in a release build
/// (ELE-54 swaps in the Overpass repository).
///
/// Modes: data (default), [FakeFacilityRepository.empty] and
/// [FakeFacilityRepository.failing] with any [FacilityErrorKind].
class FakeFacilityRepository implements FacilityRepository {
  FakeFacilityRepository({
    List<Facility>? facilities,
    this.failWith,
    this.latency = Duration.zero,
  }) : _facilities = facilities ?? fixtures;

  FakeFacilityRepository.empty({Duration latency = Duration.zero})
    : this(facilities: const [], latency: latency);

  FakeFacilityRepository.failing(
    FacilityErrorKind kind, {
    Duration latency = Duration.zero,
  }) : this(failWith: kind, latency: latency);

  static const maxResults = 100;

  /// Metro Manila fixtures. Their [Facility.distanceKm] is a placeholder; the
  /// repository recomputes it from each query center.
  ///
  /// Two pairs are deliberately stored out of sorted order:
  /// - "Sample Urology Clinic" and "Sample Men's Health Clinic" share coordinates, so the name breaks the tie.
  /// - "Sample District Hospital" is mapped as a way and a node at the
  ///   same spot, so the id breaks the tie.
  static const fixtures = <Facility>[
    Facility(
      id: 'node/1001',
      name: 'Sample General Hospital',
      type: FacilityType.hospital,
      specialties: {Specialty.general, Specialty.urology},
      lat: 14.5776,
      lon: 120.9857,
      distanceKm: 0,
      phone: '+63 2 8000 0001',
      address: 'Sample Street, Manila',
      openingHours: '24/7',
    ),
    Facility(
      id: 'way/1002',
      name: 'Sample Medical Center',
      type: FacilityType.hospital,
      specialties: {Specialty.general, Specialty.fertility},
      lat: 14.5547,
      lon: 121.0450,
      distanceKm: 0,
      phone: '+63 2 8000 0002',
      address: 'Sample Street, Taguig',
      openingHours: '24/7',
    ),
    Facility(
      id: 'node/1003',
      name: 'Sample Community Hospital',
      type: FacilityType.hospital,
      specialties: {Specialty.general},
      lat: 14.5586,
      lon: 121.0147,
      distanceKm: 0,
      phone: '+63 2 8000 0003',
      address: 'Sample Street, Makati',
      openingHours: '24/7',
    ),
    // Equal distance pair, stored in reverse name order.
    Facility(
      id: 'node/3001',
      name: 'Sample Urology Clinic',
      type: FacilityType.clinic,
      specialties: {Specialty.urology},
      lat: 14.4200,
      lon: 121.0300,
      distanceKm: 0,
      phone: '+63 2 8000 0004',
      address: 'Sample Street, Muntinlupa',
      openingHours: 'Mo-Sa 09:00-17:00',
    ),
    Facility(
      id: 'node/3002',
      name: "Sample Men's Health Clinic",
      type: FacilityType.clinic,
      specialties: {Specialty.andrology},
      lat: 14.4200,
      lon: 121.0300,
      distanceKm: 0,
      phone: '+63 2 8000 0005',
      address: 'Sample Street, Muntinlupa',
      openingHours: 'Mo-Sa 09:00-17:00',
    ),
    Facility(
      id: 'node/3003',
      name: 'Sample Fertility Center',
      type: FacilityType.clinic,
      specialties: {Specialty.fertility},
      lat: 14.6488,
      lon: 121.0509,
      distanceKm: 0,
      phone: '+63 2 8000 0006',
      address: 'Sample Street, Quezon City',
    ),
    Facility(
      id: 'node/5001',
      name: "Sample Doctor's Office (Urology)",
      type: FacilityType.doctor,
      specialties: {Specialty.urology},
      lat: 14.5649,
      lon: 121.0300,
      distanceKm: 0,
      phone: '+63 2 8000 0007',
      address: 'Sample Street, Makati',
      openingHours: 'Mo-Fr 10:00-16:00',
    ),
    // No phone, no address, no opening hours.
    Facility(
      id: 'node/5002',
      name: "Sample Doctor's Office (General)",
      type: FacilityType.doctor,
      specialties: {Specialty.general},
      lat: 14.6091,
      lon: 121.0223,
      distanceKm: 0,
    ),
    // Same hospital mapped as a way and as a node: equal name and distance.
    Facility(
      id: 'way/6002',
      name: 'Sample District Hospital',
      type: FacilityType.hospital,
      specialties: {Specialty.general},
      lat: 14.6370,
      lon: 121.0330,
      distanceKm: 0,
      phone: '+63 2 8000 0008',
      address: 'Sample Street, Quezon City',
      openingHours: '24/7',
    ),
    Facility(
      id: 'node/6001',
      name: 'Sample District Hospital',
      type: FacilityType.hospital,
      specialties: {Specialty.general},
      lat: 14.6370,
      lon: 121.0330,
      distanceKm: 0,
      phone: '+63 2 8000 0008',
    ),
  ];

  /// When set, [findNearby] throws a [FacilityException] of this kind.
  final FacilityErrorKind? failWith;

  /// Simulated response time, so the UI can show its loading state.
  final Duration latency;

  final List<Facility> _facilities;

  int _callCount = 0;
  FacilityQuery? _lastQuery;

  /// Number of [findNearby] calls, including failed ones.
  int get callCount => _callCount;

  /// The query of the latest [findNearby] call, or null if none yet.
  FacilityQuery? get lastQuery => _lastQuery;

  @override
  Future<List<Facility>> findNearby(FacilityQuery query) async {
    _callCount++;
    _lastQuery = query;
    if (latency > Duration.zero) await Future<void>.delayed(latency);

    final kind = failWith;
    if (kind != null) throw FacilityException(kind, _messages[kind]!);

    final results = <Facility>[
      for (final f in _facilities)
        if (_withDistance(f, query) case final located
            when located.distanceKm <= query.radiusKm)
          located,
    ]..sort(_byDistanceNameId);
    return results.take(maxResults).toList();
  }

  static Facility _withDistance(Facility f, FacilityQuery q) => Facility(
    id: f.id,
    name: f.name,
    type: f.type,
    specialties: f.specialties,
    lat: f.lat,
    lon: f.lon,
    distanceKm: haversineKm(q.lat, q.lon, f.lat, f.lon),
    phone: f.phone,
    address: f.address,
    openingHours: f.openingHours,
  );

  static const _messages = {
    FacilityErrorKind.network: 'Could not reach the facility service.',
    FacilityErrorKind.timeout: 'The facility search timed out.',
    FacilityErrorKind.rateLimited: 'The facility service is busy.',
    FacilityErrorKind.serverError: 'The facility service had an error.',
    FacilityErrorKind.badResponse: 'The facility service sent a bad response.',
  };

  static int _byDistanceNameId(Facility a, Facility b) {
    final byDistance = a.distanceKm.compareTo(b.distanceKm);
    if (byDistance != 0) return byDistance;
    final byName = a.name.compareTo(b.name);
    if (byName != 0) return byName;
    return a.id.compareTo(b.id);
  }
}

import 'facility.dart';

/// Search area for [FacilityRepository.findNearby].
/// Contract: docs/contracts/hospitals.md §3.
class FacilityQuery {
  FacilityQuery({required this.lat, required this.lon, this.radiusKm = 15}) {
    if (!(lat >= -90 && lat <= 90)) {
      throw ArgumentError.value(lat, 'lat', 'must be within -90..90');
    }
    if (!(lon >= -180 && lon <= 180)) {
      throw ArgumentError.value(lon, 'lon', 'must be within -180..180');
    }
    if (!(radiusKm > 0 && radiusKm <= maxRadiusKm)) {
      throw ArgumentError.value(
        radiusKm,
        'radiusKm',
        'must be within 0..$maxRadiusKm',
      );
    }
  }

  static const maxRadiusKm = 50.0;

  final double lat;
  final double lon;
  final double radiusKm;
}

enum FacilityErrorKind {
  network,
  timeout,
  rateLimited,
  serverError,
  badResponse,
}

/// Thrown by [FacilityRepository] on failure. The message never contains
/// coordinates or response bodies (contract §7).
class FacilityException implements Exception {
  const FacilityException(this.kind, this.message);

  final FacilityErrorKind kind;
  final String message;

  @override
  String toString() => 'FacilityException(${kind.name}): $message';
}

abstract interface class FacilityRepository {
  /// All facility types within the radius, sorted by distanceKm ascending,
  /// ties broken by name, then id. At most 100 results.
  /// Throws [FacilityException] on failure. Returns [] when nothing is found.
  Future<List<Facility>> findNearby(FacilityQuery query);
}

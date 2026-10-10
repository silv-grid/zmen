import '../../features/doctor/domain/location_service.dart';

/// Deterministic [LocationService] for tests and the UI. The default position
/// is a generic point in Metro Manila, not a real person's location.
class FakeLocationService implements LocationService {
  FakeLocationService({
    LocationStatus status = LocationStatus.granted,
    this.position = const (lat: 14.5995, lon: 120.9842),
    this.statusAfterRequest,
  }) : currentStatus = status;

  LocationStatus currentStatus;
  ({double lat, double lon}) position;

  /// Status after [request]; null keeps [currentStatus].
  LocationStatus? statusAfterRequest;

  int requestCount = 0;
  int openAppSettingsCount = 0;
  int openLocationSettingsCount = 0;

  @override
  Future<LocationStatus> status() async => currentStatus;

  @override
  Future<LocationStatus> request() async {
    requestCount++;
    currentStatus = statusAfterRequest ?? currentStatus;
    return currentStatus;
  }

  @override
  Future<({double lat, double lon})> current() async {
    if (currentStatus != LocationStatus.granted) {
      throw StateError(
        'LocationService.current() requires LocationStatus.granted, '
        'got ${currentStatus.name}',
      );
    }
    return position;
  }

  @override
  Future<void> openAppSettings() async => openAppSettingsCount++;

  @override
  Future<void> openLocationSettings() async => openLocationSettingsCount++;
}

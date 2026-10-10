enum LocationStatus { granted, denied, deniedForever, servicesOff }

/// Device location, separate from the facility repository so it can be faked.
/// Contract: docs/contracts/hospitals.md section 4. Coordinates are never
/// logged (section 7).
abstract interface class LocationService {
  Future<LocationStatus> status();

  /// Prompts only when the permission is plain `denied`. Never prompts when
  /// location services are off or the permission is `deniedForever`.
  Future<LocationStatus> request();

  /// Only call when [status] is [LocationStatus.granted].
  ///
  /// Throws [StateError] otherwise. A granted call can also throw
  /// `TimeoutException` when no fix arrives within the time limit, and the
  /// platform's own errors (for example `LocationServiceDisabledException`
  /// if services are switched off after the status check). Callers show their
  /// error state for any of these.
  Future<({double lat, double lon})> current();

  Future<void> openAppSettings();

  Future<void> openLocationSettings();
}

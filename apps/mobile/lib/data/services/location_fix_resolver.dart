import 'package:geolocator/geolocator.dart';

typedef LocationFix = ({double lat, double lon});

/// Gets a device fix through a chain of fallbacks. With only approximate
/// permission the fused provider can wait forever for a network fix (the
/// Android emulator never feeds one), so after it fails we try its cached fix,
/// then the platform LocationManager, then its cached fix.
///
/// A cached fix of any age is accepted: a city-level position is good enough
/// for a "nearby" list and the user can retry. Trade-off: it may be stale
/// after travelling.
class LocationFixResolver {
  const LocationFixResolver({required this.current, required this.lastKnown});

  final Future<LocationFix> Function({required bool forceLocationManager})
  current;
  final Future<LocationFix?> Function({required bool forceLocationManager})
  lastKnown;

  /// Throws the first error when every step fails. Permission and
  /// service-disabled errors are rethrown at once: another provider cannot
  /// fix them.
  Future<LocationFix> resolve() async {
    Object? firstError;
    StackTrace? firstStack;
    for (final force in const [false, true]) {
      try {
        return await current(forceLocationManager: force);
      } on PermissionDeniedException {
        rethrow;
      } on LocationServiceDisabledException {
        rethrow;
      } catch (e, s) {
        firstError ??= e;
        firstStack ??= s;
      }
      try {
        final cached = await lastKnown(forceLocationManager: force);
        if (cached != null) return cached;
      } catch (_) {
        // A failing cache lookup is the same as no cached fix.
      }
    }
    Error.throwWithStackTrace(firstError!, firstStack!);
  }
}

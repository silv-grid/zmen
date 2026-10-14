import 'dart:async';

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
///
/// Every call is bounded by a Dart-side timeout so [resolve] always finishes.
/// `current` gets [currentTimeout], slightly above the plugin's own 10 s limit
/// so the plugin normally fires first; `lastKnown` gets [lastKnownTimeout].
/// Worst case is 2 x 12 + 2 x 3 = 30 s in theory, about 20 s in practice when
/// the plugin limit fires.
class LocationFixResolver {
  const LocationFixResolver({
    required this.current,
    required this.lastKnown,
    this.currentTimeout = const Duration(seconds: 12),
    this.lastKnownTimeout = const Duration(seconds: 3),
  });

  final Future<LocationFix> Function({required bool forceLocationManager})
  current;
  final Future<LocationFix?> Function({required bool forceLocationManager})
  lastKnown;
  final Duration currentTimeout;
  final Duration lastKnownTimeout;

  /// Throws the first error when every step fails. Permission and
  /// service-disabled errors are rethrown at once: another provider cannot
  /// fix them.
  Future<LocationFix> resolve() async {
    Object? firstError;
    StackTrace? firstStack;
    for (final force in const [false, true]) {
      try {
        return await current(
          forceLocationManager: force,
        ).timeout(currentTimeout);
      } on PermissionDeniedException {
        rethrow;
      } on LocationServiceDisabledException {
        rethrow;
      } catch (e, s) {
        firstError ??= e;
        firstStack ??= s;
      }
      try {
        final cached = await lastKnown(
          forceLocationManager: force,
        ).timeout(lastKnownTimeout);
        if (cached != null) return cached;
      } catch (_) {
        // A failing cache lookup is the same as no cached fix.
      }
    }
    Error.throwWithStackTrace(firstError!, firstStack!);
  }
}

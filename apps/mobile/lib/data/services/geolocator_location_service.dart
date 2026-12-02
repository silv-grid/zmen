import 'package:geolocator/geolocator.dart';

import '../../features/doctor/domain/location_service.dart';
import 'location_fix_resolver.dart';

class GeolocatorLocationService implements LocationService {
  static const _timeLimit = Duration(seconds: 10);

  @override
  Future<LocationStatus> status() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationStatus.servicesOff;
    }
    return _map(await Geolocator.checkPermission());
  }

  @override
  Future<LocationStatus> request() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationStatus.servicesOff;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return _map(permission);
  }

  @override
  Future<({double lat, double lon})> current() async {
    final status = await this.status();
    if (status != LocationStatus.granted) {
      throw StateError(
        'LocationService.current() requires LocationStatus.granted, '
        'got ${status.name}',
      );
    }
    return LocationFixResolver(
      current: ({required forceLocationManager}) async {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: AndroidSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: _timeLimit,
            forceLocationManager: forceLocationManager,
          ),
        );
        return (lat: position.latitude, lon: position.longitude);
      },
      lastKnown: ({required forceLocationManager}) async {
        final position = await Geolocator.getLastKnownPosition(
          forceAndroidLocationManager: forceLocationManager,
        );
        return position == null
            ? null
            : (lat: position.latitude, lon: position.longitude);
      },
    ).resolve();
  }

  @override
  Future<void> openAppSettings() async {
    await Geolocator.openAppSettings();
  }

  @override
  Future<void> openLocationSettings() async {
    await Geolocator.openLocationSettings();
  }

  static LocationStatus _map(LocationPermission permission) =>
      switch (permission) {
        LocationPermission.whileInUse ||
        LocationPermission.always => LocationStatus.granted,
        LocationPermission.deniedForever => LocationStatus.deniedForever,
        LocationPermission.denied ||
        LocationPermission.unableToDetermine => LocationStatus.denied,
      };
}

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:zmen_mobile/data/services/geolocator_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/location_service.dart';

/// Extends (not implements) the platform so the instance token check passes.
class _FakePlatform extends GeolocatorPlatform {
  bool servicesEnabled = true;
  LocationPermission permission = LocationPermission.whileInUse;
  LocationPermission permissionAfterRequest = LocationPermission.whileInUse;
  Object? positionError;
  int requestCount = 0;
  int positionCalls = 0;
  int appSettingsCalls = 0;
  int locationSettingsCalls = 0;
  LocationSettings? lastSettings;

  @override
  Future<bool> isLocationServiceEnabled() async => servicesEnabled;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    requestCount++;
    permission = permissionAfterRequest;
    return permission;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    positionCalls++;
    lastSettings = locationSettings;
    final error = positionError;
    if (error != null) throw error;
    return Position(
      latitude: 14.5995,
      longitude: 120.9842,
      timestamp: DateTime(2026, 10, 10),
      accuracy: 10,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }

  @override
  Future<bool> openAppSettings() async {
    appSettingsCalls++;
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    locationSettingsCalls++;
    return true;
  }
}

void main() {
  late _FakePlatform platform;
  late GeolocatorLocationService service;
  late GeolocatorPlatform original;

  setUp(() {
    original = GeolocatorPlatform.instance;
    platform = _FakePlatform();
    GeolocatorPlatform.instance = platform;
    service = GeolocatorLocationService();
  });

  tearDown(() => GeolocatorPlatform.instance = original);

  group('status', () {
    test('whileInUse and always are granted', () async {
      platform.permission = LocationPermission.whileInUse;
      expect(await service.status(), LocationStatus.granted);
      platform.permission = LocationPermission.always;
      expect(await service.status(), LocationStatus.granted);
    });

    test('denied and unableToDetermine are denied', () async {
      platform.permission = LocationPermission.denied;
      expect(await service.status(), LocationStatus.denied);
      platform.permission = LocationPermission.unableToDetermine;
      expect(await service.status(), LocationStatus.denied);
    });

    test('deniedForever is deniedForever', () async {
      platform.permission = LocationPermission.deniedForever;
      expect(await service.status(), LocationStatus.deniedForever);
    });

    test('services off wins over any permission', () async {
      platform.servicesEnabled = false;
      for (final p in LocationPermission.values) {
        platform.permission = p;
        expect(await service.status(), LocationStatus.servicesOff);
      }
    });
  });

  group('request', () {
    test('services off returns servicesOff without prompting', () async {
      platform.servicesEnabled = false;
      platform.permission = LocationPermission.denied;
      expect(await service.request(), LocationStatus.servicesOff);
      expect(platform.requestCount, 0);
    });

    test('denied then granted after the prompt', () async {
      platform.permission = LocationPermission.denied;
      platform.permissionAfterRequest = LocationPermission.whileInUse;
      expect(await service.request(), LocationStatus.granted);
      expect(platform.requestCount, 1);
    });

    test('denied then denied again', () async {
      platform.permission = LocationPermission.denied;
      platform.permissionAfterRequest = LocationPermission.denied;
      expect(await service.request(), LocationStatus.denied);
    });

    test('denied then deniedForever after the prompt', () async {
      platform.permission = LocationPermission.denied;
      platform.permissionAfterRequest = LocationPermission.deniedForever;
      expect(await service.request(), LocationStatus.deniedForever);
    });

    test('already deniedForever does not prompt', () async {
      platform.permission = LocationPermission.deniedForever;
      expect(await service.request(), LocationStatus.deniedForever);
      expect(platform.requestCount, 0);
    });

    test('already granted does not prompt', () async {
      expect(await service.request(), LocationStatus.granted);
      expect(platform.requestCount, 0);
    });
  });

  group('current', () {
    test('returns the platform position when granted', () async {
      final p = await service.current();
      expect(p.lat, 14.5995);
      expect(p.lon, 120.9842);
    });

    test('asks for medium accuracy with a time limit', () async {
      await service.current();
      expect(platform.lastSettings, isA<AndroidSettings>());
      expect(platform.lastSettings!.accuracy, LocationAccuracy.medium);
      expect(platform.lastSettings!.timeLimit, isNotNull);
    });

    for (final denied in [
      (LocationPermission.denied, LocationStatus.denied),
      (LocationPermission.deniedForever, LocationStatus.deniedForever),
    ]) {
      test('throws StateError when ${denied.$2.name}', () async {
        platform.permission = denied.$1;
        await expectLater(service.current(), throwsStateError);
        expect(platform.positionCalls, 0);
      });
    }

    test('throws StateError when services are off', () async {
      platform.servicesEnabled = false;
      await expectLater(service.current(), throwsStateError);
      expect(platform.positionCalls, 0);
    });

    test('StateError message names the status, not coordinates', () async {
      platform.permission = LocationPermission.deniedForever;
      await expectLater(
        service.current(),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('deniedForever'),
          ),
        ),
      );
    });

    test('propagates TimeoutException from the platform', () async {
      platform.positionError = TimeoutException('no fix');
      await expectLater(service.current(), throwsA(isA<TimeoutException>()));
    });

    test('propagates platform errors', () async {
      platform.positionError = const LocationServiceDisabledException();
      await expectLater(
        service.current(),
        throwsA(isA<LocationServiceDisabledException>()),
      );
    });
  });

  test('open settings delegate to the platform', () async {
    await service.openAppSettings();
    await service.openLocationSettings();
    expect(platform.appSettingsCalls, 1);
    expect(platform.locationSettingsCalls, 1);
  });
}

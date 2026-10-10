import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/location_service.dart';

void main() {
  test('defaults to granted at a generic Metro Manila point', () async {
    final fake = FakeLocationService();
    expect(await fake.status(), LocationStatus.granted);
    final p = await fake.current();
    expect(p.lat, 14.5995);
    expect(p.lon, 120.9842);
  });

  test('status can be set to each value', () async {
    final fake = FakeLocationService();
    for (final s in LocationStatus.values) {
      fake.currentStatus = s;
      expect(await fake.status(), s);
    }
  });

  test('position can be set', () async {
    final fake = FakeLocationService()..position = (lat: 10.0, lon: 124.0);
    expect(await fake.current(), (lat: 10.0, lon: 124.0));
  });

  test('current throws StateError unless granted', () async {
    for (final s in LocationStatus.values.where(
      (s) => s != LocationStatus.granted,
    )) {
      final fake = FakeLocationService(status: s);
      await expectLater(fake.current(), throwsStateError);
    }
  });

  test('request moves to statusAfterRequest and counts', () async {
    final fake = FakeLocationService(
      status: LocationStatus.denied,
      statusAfterRequest: LocationStatus.granted,
    );
    expect(await fake.request(), LocationStatus.granted);
    expect(await fake.status(), LocationStatus.granted);
    expect(fake.requestCount, 1);
  });

  test(
    'request keeps the current status when no outcome is configured',
    () async {
      final fake = FakeLocationService(status: LocationStatus.deniedForever);
      expect(await fake.request(), LocationStatus.deniedForever);
    },
  );

  test('open settings calls are counted', () async {
    final fake = FakeLocationService();
    await fake.openAppSettings();
    await fake.openLocationSettings();
    await fake.openLocationSettings();
    expect(fake.openAppSettingsCount, 1);
    expect(fake.openLocationSettingsCount, 2);
  });
}

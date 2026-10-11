// ELE-55: the four location states (granted, denied, permanently denied,
// services off) on both pages that use the LocationGate, plus the transitions
// out of the blocked states. location_gate_test.dart covers the gate alone;
// this file covers it as wired into Find a Hospital and Call a Doctor
// (docs/contracts/hospitals.md §4).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/location_service.dart';
import 'package:zmen_mobile/features/doctor/presentation/call_doctor_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';

import 'helpers/stub_tile_provider.dart';

// Within 15 km of the fake location (14.5995, 120.9842).
const _doctor = Facility(
  id: 'node/21',
  name: 'Permission Test Doctor',
  type: FacilityType.doctor,
  specialties: {Specialty.general},
  lat: 14.6000,
  lon: 120.9850,
  distanceKm: 0,
  phone: '+63 2 8000 0021',
);
const _hospital = Facility(
  id: 'node/22',
  name: 'Permission Test Hospital',
  type: FacilityType.hospital,
  specialties: {Specialty.general},
  lat: 14.6010,
  lon: 120.9860,
  distanceKm: 0,
  phone: '+63 2 8000 0022',
);

class _CountingRepository implements FacilityRepository {
  final queries = <FacilityQuery>[];

  final _inner = FakeFacilityRepository(facilities: const [_doctor, _hospital]);

  @override
  Future<List<Facility>> findNearby(FacilityQuery query) {
    queries.add(query);
    return _inner.findNearby(query);
  }
}

/// What each blocked status must show.
typedef _Blocked = ({
  LocationStatus status,
  String title,
  String action,
  int Function(FakeLocationService) calls,
});

final _blocked = <_Blocked>[
  (
    status: LocationStatus.denied,
    title: 'Find care near you',
    action: 'Allow location',
    calls: (s) => s.requestCount,
  ),
  (
    status: LocationStatus.deniedForever,
    title: 'Location access is blocked',
    action: 'Open app settings',
    calls: (s) => s.openAppSettingsCount,
  ),
  (
    status: LocationStatus.servicesOff,
    title: 'Location is turned off',
    action: 'Open location settings',
    calls: (s) => s.openLocationSettingsCount,
  ),
];

const _allActions = [
  'Allow location',
  'Open app settings',
  'Open location settings',
];

/// Total of the three service-method counters.
int _totalCalls(FakeLocationService s) =>
    s.requestCount + s.openAppSettingsCount + s.openLocationSettingsCount;

final _panel = find.byKey(const Key('location-permission-panel'));

void _expectOnlyAction(_Blocked b) {
  expect(find.text(b.title), findsOneWidget);
  expect(find.text(b.action), findsOneWidget);
  for (final other in _allActions.where((a) => a != b.action)) {
    expect(find.text(other), findsNothing);
  }
}

void main() {
  group('Find a Hospital', () {
    Future<void> pumpPage(
      WidgetTester tester,
      FakeLocationService location,
      _CountingRepository repo,
    ) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: FindHospitalPage(
            facilityRepository: repo,
            locationService: location,
            tileProvider: StubTileProvider(),
          ),
        ),
      );
      await settle(tester);
    }

    testWidgets('granted: map and results, no panel', (tester) async {
      final repo = _CountingRepository();
      await pumpPage(tester, FakeLocationService(), repo);

      expect(_panel, findsNothing);
      expect(find.text('Location enabled • Near you'), findsOneWidget);
      expect(find.text('Permission Test Hospital'), findsWidgets);
      expect(repo.queries, hasLength(1));
    });

    for (final b in _blocked) {
      testWidgets('${b.status.name}: panel, action, browse, no results', (
        tester,
      ) async {
        final repo = _CountingRepository();
        final service = FakeLocationService(status: b.status);
        await pumpPage(tester, service, repo);

        expect(_panel, findsOneWidget);
        _expectOnlyAction(b);
        expect(find.text('Browse the map instead'), findsOneWidget);
        expect(find.text('Permission Test Hospital'), findsNothing);
        expect(repo.queries, isEmpty);
        expect(_totalCalls(service), 0);
      });

      testWidgets('${b.status.name}: "${b.action}" calls only its method', (
        tester,
      ) async {
        final repo = _CountingRepository();
        final service = FakeLocationService(status: b.status);
        await pumpPage(tester, service, repo);

        await tester.tap(find.text(b.action));
        await settle(tester);

        expect(b.calls(service), 1);
        expect(_totalCalls(service), 1);
        // Nothing was granted, so the panel stays and nothing is fetched.
        expect(_panel, findsOneWidget);
        expect(repo.queries, isEmpty);
      });
    }

    testWidgets('granting after denial loads the results', (tester) async {
      final repo = _CountingRepository();
      final service = FakeLocationService(
        status: LocationStatus.denied,
        statusAfterRequest: LocationStatus.granted,
      );
      await pumpPage(tester, service, repo);
      expect(_panel, findsOneWidget);
      expect(find.text('Permission Test Hospital'), findsNothing);

      await tester.tap(find.text('Allow location'));
      await settle(tester);

      expect(service.requestCount, 1);
      expect(_panel, findsNothing);
      expect(find.text('Location enabled • Near you'), findsOneWidget);
      expect(find.text('Permission Test Hospital'), findsWidgets);
      expect(repo.queries, hasLength(1));
      expect(repo.queries.single.lat, service.position.lat);
      expect(repo.queries.single.lon, service.position.lon);
    });

    testWidgets('refused again moves the panel to Open app settings', (
      tester,
    ) async {
      final repo = _CountingRepository();
      final service = FakeLocationService(
        status: LocationStatus.denied,
        statusAfterRequest: LocationStatus.deniedForever,
      );
      await pumpPage(tester, service, repo);

      await tester.tap(find.text('Allow location'));
      await settle(tester);

      _expectOnlyAction(_blocked[1]);
      expect(repo.queries, isEmpty);
    });

    testWidgets('returning from system settings with a grant loads results', (
      tester,
    ) async {
      final repo = _CountingRepository();
      final service = FakeLocationService(status: LocationStatus.deniedForever);
      await pumpPage(tester, service, repo);
      await tester.tap(find.text('Open app settings'));
      await settle(tester);
      expect(service.openAppSettingsCount, 1);

      service.currentStatus = LocationStatus.granted;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);

      expect(_panel, findsNothing);
      expect(find.text('Permission Test Hospital'), findsWidgets);
      expect(repo.queries, hasLength(1));
    });
  });

  group('Call a Doctor', () {
    Future<void> pumpPage(
      WidgetTester tester,
      FakeLocationService location,
      _CountingRepository repo,
    ) async {
      tester.view.physicalSize = const Size(393, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CallDoctorPage(
            facilityRepository: repo,
            locationService: location,
            tileProvider: StubTileProvider(),
          ),
        ),
      );
      await settle(tester);
    }

    final doctorRow = find.byKey(const Key('doctor-row-node/21'));
    final dialerInPanel = find.descendant(
      of: _panel,
      matching: find.byKey(const Key('dialer-button')),
    );

    testWidgets('granted: nearby doctors, no panel', (tester) async {
      final repo = _CountingRepository();
      await pumpPage(tester, FakeLocationService(), repo);

      expect(_panel, findsNothing);
      expect(doctorRow, findsOneWidget);
      expect(find.text('Permission Test Doctor'), findsOneWidget);
      // Only doctors are listed, not the hospital in the same results.
      expect(find.text('Permission Test Hospital'), findsNothing);
      expect(repo.queries, hasLength(1));
    });

    for (final b in _blocked) {
      testWidgets('${b.status.name}: panel, action, dialer, no doctors', (
        tester,
      ) async {
        final repo = _CountingRepository();
        final service = FakeLocationService(status: b.status);
        await pumpPage(tester, service, repo);

        expect(_panel, findsOneWidget);
        _expectOnlyAction(b);
        expect(dialerInPanel, findsOneWidget);
        expect(doctorRow, findsNothing);
        expect(find.byKey(const Key('hospital-row')), findsOneWidget);
        expect(repo.queries, isEmpty);
        expect(_totalCalls(service), 0);
      });

      testWidgets('${b.status.name}: "${b.action}" calls only its method', (
        tester,
      ) async {
        final repo = _CountingRepository();
        final service = FakeLocationService(status: b.status);
        await pumpPage(tester, service, repo);

        await tester.tap(find.text(b.action));
        await settle(tester);

        expect(b.calls(service), 1);
        expect(_totalCalls(service), 1);
        expect(_panel, findsOneWidget);
        expect(repo.queries, isEmpty);
      });
    }

    testWidgets('granting after denial loads the doctors', (tester) async {
      final repo = _CountingRepository();
      final service = FakeLocationService(
        status: LocationStatus.denied,
        statusAfterRequest: LocationStatus.granted,
      );
      await pumpPage(tester, service, repo);
      expect(doctorRow, findsNothing);

      await tester.tap(find.text('Allow location'));
      await settle(tester);

      expect(service.requestCount, 1);
      expect(_panel, findsNothing);
      expect(doctorRow, findsOneWidget);
      expect(find.byKey(const Key('dialer-button')), findsOneWidget);
      expect(repo.queries, hasLength(1));
      expect(repo.queries.single.lat, service.position.lat);
    });

    testWidgets('refused again moves the panel to Open app settings', (
      tester,
    ) async {
      final repo = _CountingRepository();
      final service = FakeLocationService(
        status: LocationStatus.denied,
        statusAfterRequest: LocationStatus.deniedForever,
      );
      await pumpPage(tester, service, repo);

      await tester.tap(find.text('Allow location'));
      await settle(tester);

      _expectOnlyAction(_blocked[1]);
      expect(dialerInPanel, findsOneWidget);
      expect(repo.queries, isEmpty);
    });

    testWidgets('turning location services on and returning loads doctors', (
      tester,
    ) async {
      final repo = _CountingRepository();
      final service = FakeLocationService(status: LocationStatus.servicesOff);
      await pumpPage(tester, service, repo);
      await tester.tap(find.text('Open location settings'));
      await settle(tester);
      expect(service.openLocationSettingsCount, 1);

      service.currentStatus = LocationStatus.granted;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);

      expect(_panel, findsNothing);
      expect(doctorRow, findsOneWidget);
      expect(repo.queries, hasLength(1));
    });
  });
}

/// Gate check, position fix, then the facility fetch; bounded, no timers.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

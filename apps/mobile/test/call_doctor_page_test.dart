import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'helpers/fake_app_services.dart';
import 'package:zmen_mobile/data/models/risk_level.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_relevance.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/location_service.dart';
import 'package:zmen_mobile/features/doctor/presentation/call_doctor_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';

import 'helpers/stub_tile_provider.dart';

// Within 15 km of the fake location (14.5995, 120.9842), nearest first.
const _near = Facility(
  id: 'node/11',
  name: 'Alpha Family Doctor',
  type: FacilityType.doctor,
  specialties: {Specialty.general},
  lat: 14.6000,
  lon: 120.9850,
  distanceKm: 0,
  phone: '+63 2 8000 0011',
);
const _urologist = Facility(
  id: 'node/12',
  name: 'Beta Urology Doctor',
  type: FacilityType.doctor,
  specialties: {Specialty.urology},
  lat: 14.6100,
  lon: 120.9900,
  distanceKm: 0,
  phone: '+63 2 8000 0012',
);
const _noPhone = Facility(
  id: 'node/13',
  name: 'Gamma Fertility Doctor',
  type: FacilityType.doctor,
  specialties: {Specialty.fertility},
  lat: 14.6200,
  lon: 120.9950,
  distanceKm: 0,
);
const _hospital = Facility(
  id: 'node/14',
  name: 'Delta General Hospital',
  type: FacilityType.hospital,
  specialties: {Specialty.general},
  lat: 14.6001,
  lon: 120.9851,
  distanceKm: 0,
  phone: '+63 2 8000 0014',
);
const _clinic = Facility(
  id: 'node/15',
  name: 'Epsilon Clinic',
  type: FacilityType.clinic,
  specialties: {Specialty.urology},
  lat: 14.6002,
  lon: 120.9852,
  distanceKm: 0,
  phone: '+63 2 8000 0015',
);

const _highRisk = ScreeningContext(
  risk: RiskLevel.high,
  phAbnormal: false,
  concentrationAbnormal: false,
);

class _CountingRepository implements FacilityRepository {
  _CountingRepository(this.inner);

  final FacilityRepository inner;
  final queries = <FacilityQuery>[];

  @override
  Future<List<Facility>> findNearby(FacilityQuery query) {
    queries.add(query);
    return inner.findNearby(query);
  }
}

/// The first call fails; later calls wait on [pending].
class _PendingRetryRepository implements FacilityRepository {
  final pending = <Completer<List<Facility>>>[];
  int calls = 0;

  @override
  Future<List<Facility>> findNearby(FacilityQuery query) {
    calls++;
    if (calls == 1) {
      return Future.error(
        const FacilityException(FacilityErrorKind.network, 't'),
      );
    }
    final c = Completer<List<Facility>>();
    pending.add(c);
    return c.future;
  }
}

Future<void> _pump(
  WidgetTester tester, {
  FacilityRepository? repository,
  LocationService? location,
  ScreeningContext? context,
  void Function(Facility)? onCall,
  VoidCallback? onDialer,
}) async {
  tester.view.physicalSize = const Size(393, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: CallDoctorPage(
        facilityRepository:
            repository ??
            FakeFacilityRepository(
              facilities: const [
                _noPhone,
                _urologist,
                _near,
                _hospital,
                _clinic,
              ],
            ),
        locationService: location ?? FakeLocationService(),
        screeningContext: context,
        onCall: onCall,
        onOpenDialer: onDialer,
        tileProvider: StubTileProvider(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _dialerIn(String containerKey) => find.descendant(
  of: find.byKey(Key(containerKey)),
  matching: find.byKey(const Key('dialer-button')),
);

Finder _row(String id) => find.byKey(Key('doctor-row-$id'));

List<String> _rowIds(WidgetTester tester) => [
  for (final w
      in find
          .byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('doctor-row-'),
          )
          .evaluate())
    (w.widget.key! as ValueKey<String>).value.substring('doctor-row-'.length),
];

void main() {
  group('orderDoctors', () {
    const a = Facility(
      id: 'a',
      name: 'A',
      type: FacilityType.doctor,
      specialties: {Specialty.general},
      lat: 0,
      lon: 0,
      distanceKm: 1,
    );
    const b = Facility(
      id: 'b',
      name: 'B',
      type: FacilityType.doctor,
      specialties: {Specialty.urology},
      lat: 0,
      lon: 0,
      distanceKm: 2,
    );
    const c = Facility(
      id: 'c',
      name: 'C',
      type: FacilityType.doctor,
      specialties: {Specialty.andrology},
      lat: 0,
      lon: 0,
      distanceKm: 3,
    );

    test('keeps only doctors, in the order given, without a context', () {
      expect(orderDoctors([a, _hospital, b, _clinic, c], null), [a, b, c]);
    });

    test('puts the matching doctors first and hides nothing', () {
      expect(orderDoctors([a, b, c], _highRisk), [b, c, a]);
    });

    test('an all-nearby context changes nothing', () {
      const unknown = ScreeningContext(
        risk: RiskLevel.unknown,
        phAbnormal: false,
        concentrationAbnormal: false,
      );
      expect(orderDoctors([a, b, c], unknown), [a, b, c]);
    });
  });

  group('doctor list', () {
    testWidgets('lists doctors only, nearest first, with the OSM fields', (
      tester,
    ) async {
      await _pump(tester);
      expect(_rowIds(tester), ['node/11', 'node/12', 'node/13']);
      expect(find.text('Alpha Family Doctor'), findsOneWidget);
      expect(find.text('Delta General Hospital'), findsNothing);
      expect(find.text('Epsilon Clinic'), findsNothing);
      // Specialty and distance come from the facility.
      expect(
        find.descendant(of: _row('node/12'), matching: find.text('Urology')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _row('node/11'),
          matching: find.textContaining(' km'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Call appears only for doctors with a phone', (tester) async {
      Facility? called;
      await _pump(tester, onCall: (f) => called = f);
      Finder callIn(String id) =>
          find.descendant(of: _row(id), matching: find.text('Call'));
      expect(callIn('node/11'), findsOneWidget);
      expect(callIn('node/12'), findsOneWidget);
      expect(callIn('node/13'), findsNothing);
      await tester.tap(callIn('node/12'));
      expect(called?.id, 'node/12');
    });

    testWidgets('a screening context puts matching doctors first', (
      tester,
    ) async {
      await _pump(tester, context: _highRisk);
      expect(_rowIds(tester), ['node/12', 'node/11', 'node/13']);
    });

    testWidgets('asks the repository once, with the default radius', (
      tester,
    ) async {
      final repo = _CountingRepository(
        FakeFacilityRepository(facilities: const [_near]),
      );
      await _pump(tester, repository: repo);
      expect(repo.queries, hasLength(1));
      expect(
        repo.queries.single.radiusKm,
        FacilityQuery(lat: 0, lon: 0).radiusKm,
      );
    });

    testWidgets('shows three doctors and expands to all', (tester) async {
      final many = [
        for (var i = 0; i < 5; i++)
          Facility(
            id: 'node/$i',
            name: 'Doctor $i',
            type: FacilityType.doctor,
            specialties: const {},
            lat: 14.60 + i * 0.001,
            lon: 120.985,
            distanceKm: 0,
          ),
      ];
      await _pump(tester, repository: FakeFacilityRepository(facilities: many));
      expect(_rowIds(tester), hasLength(3));
      await tester.tap(find.text('Show all 5'));
      await tester.pumpAndSettle();
      expect(_rowIds(tester), hasLength(5));
    });
  });

  group('fixed content', () {
    testWidgets('keeps the disclaimer and promises nothing fake', (
      tester,
    ) async {
      await _pump(tester);
      expect(
        find.textContaining('Screening support only, not a diagnosis'),
        findsWidgets,
      );
      for (final banned in [
        'Julian',
        'On Call',
        'On-Demand',
        '2 min',
        'Standard rate',
        'Video',
        'Verified',
        'Telehealth',
        'board-certified',
        'miles',
      ]) {
        expect(
          find.textContaining(banned, findRichText: true),
          findsNothing,
          reason: banned,
        );
      }
    });

    testWidgets('the hospital row opens FindHospitalPage', (tester) async {
      await _pump(tester);
      await tester.tap(find.byKey(const Key('hospital-row')));
      await tester.pumpAndSettle();
      expect(find.byType(FindHospitalPage), findsOneWidget);
    });

    testWidgets('the hospital row forwards the screening context', (
      tester,
    ) async {
      await _pump(tester, context: _highRisk);
      await tester.tap(find.byKey(const Key('hospital-row')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FindHospitalPage>(find.byType(FindHospitalPage))
            .screeningContext,
        _highRisk,
      );
    });

    testWidgets('the hospital row forwards no context when there is none', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.byKey(const Key('hospital-row')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FindHospitalPage>(find.byType(FindHospitalPage))
            .screeningContext,
        isNull,
      );
    });

    testWidgets('the dialer button sits in the card and calls onOpenDialer', (
      tester,
    ) async {
      var opened = 0;
      await _pump(tester, onDialer: () => opened++);
      expect(find.byKey(const Key('dialer-row')), findsNothing);
      expect(_dialerIn('doctors-card'), findsOneWidget);
      await tester.tap(find.byKey(const Key('dialer-button')));
      expect(opened, 1);
    });

    testWidgets('Call is a compact 36 dp button', (tester) async {
      await _pump(tester);
      final call = find.descendant(
        of: _row('node/11'),
        matching: find.byType(FilledButton),
      );
      expect(tester.getSize(call).height, 36);
    });

    testWidgets('the hospital row title fits on one line', (tester) async {
      await _pump(tester);
      final title = tester.getSize(
        find.text('Find Nearby Clinics & Hospitals'),
      );
      expect(title.height, lessThan(24));
    });

    testWidgets('the no-arg constructor builds', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: fakeServicesBuilder,
          home: const CallDoctorPage(),
        ),
      );
      expect(find.text('Direct Clinical Consultation'), findsOneWidget);
    });
  });

  group('states', () {
    testWidgets('loading shows the skeleton', (tester) async {
      tester.view.physicalSize = const Size(393, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CallDoctorPage(
            facilityRepository: FakeFacilityRepository(
              facilities: const [_near],
              latency: const Duration(seconds: 1),
            ),
            locationService: FakeLocationService(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('facility-list-skeleton')), findsOneWidget);
      expect(find.text('Open phone dialer'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('facility-list-skeleton')), findsNothing);
    });

    for (final (status, title) in [
      (LocationStatus.denied, 'Find care near you'),
      (LocationStatus.deniedForever, 'Location access is blocked'),
      (LocationStatus.servicesOff, 'Location is turned off'),
    ]) {
      testWidgets('${status.name}: panel, no doctors, rows stay', (
        tester,
      ) async {
        final repo = _CountingRepository(
          FakeFacilityRepository(facilities: const [_near]),
        );
        await _pump(
          tester,
          repository: repo,
          location: FakeLocationService(status: status),
        );
        expect(find.text(title), findsOneWidget);
        expect(
          find.byKey(const Key('location-permission-panel')),
          findsOneWidget,
        );
        expect(find.text('Browse the map instead'), findsNothing);
        expect(_rowIds(tester), isEmpty);
        expect(repo.queries, isEmpty);
        expect(_dialerIn('location-permission-panel'), findsOneWidget);
        expect(find.byKey(const Key('hospital-row')), findsOneWidget);
      });
    }

    testWidgets('no doctors: message, dialer and hospital fallback', (
      tester,
    ) async {
      await _pump(
        tester,
        repository: FakeFacilityRepository(facilities: const [_hospital]),
      );
      expect(find.byKey(const Key('doctors-empty')), findsOneWidget);
      expect(
        find.textContaining('No doctors found within 15 km'),
        findsOneWidget,
      );
      expect(_dialerIn('doctors-empty'), findsOneWidget);
      expect(find.byKey(const Key('hospital-row')), findsOneWidget);
    });

    testWidgets('error shows Retry, which fetches again', (tester) async {
      final repo = _CountingRepository(
        FakeFacilityRepository.failing(FacilityErrorKind.network),
      );
      await _pump(tester, repository: repo);
      expect(find.byKey(const Key('facility-error-card')), findsOneWidget);
      expect(find.byKey(const Key('dialer-button')), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(repo.queries, hasLength(2));
    });
  });

  group('ELE-90 busy retry', () {
    Finder card() => find.byKey(const Key('facility-error-card'));
    Finder spinner() => find.descendant(
      of: card(),
      matching: find.byType(CircularProgressIndicator),
    );

    Future<_PendingRetryRepository> loadFailed(WidgetTester tester) async {
      final repo = _PendingRetryRepository();
      await _pump(tester, repository: repo);
      expect(card(), findsOneWidget);
      return repo;
    }

    testWidgets('Retry keeps the card, same size, with a busy button', (
      tester,
    ) async {
      final repo = await loadFailed(tester);
      final before = tester.getSize(card());
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(repo.calls, 2);
      expect(card(), findsOneWidget);
      expect(spinner(), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      expect(find.byKey(const Key('facility-list-skeleton')), findsNothing);
      expect(find.byKey(const Key('dialer-button')), findsOneWidget);
      expect(tester.getSize(card()), before);
    });

    testWidgets('a second tap during the retry does nothing', (tester) async {
      final repo = await loadFailed(tester);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.tap(spinner(), warnIfMissed: false);
      await tester.pump();
      expect(repo.calls, 2);
    });

    testWidgets('the result replaces the busy card', (tester) async {
      final repo = await loadFailed(tester);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      repo.pending.single.complete(const [_near]);
      await tester.pump();
      await tester.pump();
      expect(card(), findsNothing);
      expect(_rowIds(tester), ['node/11']);
    });

    testWidgets('a failed retry brings the Retry button back', (tester) async {
      final repo = await loadFailed(tester);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      repo.pending.single.completeError(
        const FacilityException(FacilityErrorKind.timeout, 't'),
      );
      await tester.pump();
      await tester.pump();
      expect(card(), findsOneWidget);
      expect(spinner(), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('ELE-82 junk phone', () {
    testWidgets('Call is hidden for a doctor whose phone is not dialable', (
      tester,
    ) async {
      const junk = Facility(
        id: 'node/16',
        name: 'Junk Phone Doctor',
        type: FacilityType.doctor,
        specialties: {Specialty.general},
        lat: 14.6003,
        lon: 120.9853,
        distanceKm: 0,
        phone: 'n/a',
      );
      await _pump(
        tester,
        repository: FakeFacilityRepository(facilities: const [junk, _near]),
      );
      Finder callIn(String id) =>
          find.descendant(of: _row(id), matching: find.text('Call'));
      expect(_row('node/16'), findsOneWidget);
      expect(callIn('node/16'), findsNothing);
      expect(callIn('node/11'), findsOneWidget);
    });
  });
}

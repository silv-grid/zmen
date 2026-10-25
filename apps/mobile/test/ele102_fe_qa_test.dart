import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/location_service.dart';
import 'package:zmen_mobile/features/doctor/presentation/call_doctor_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/facility_skeletons.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/stub_tile_provider.dart';

/// ELE-102 frontend QA: the "Finding nearby care" hint shows only during the
/// first facility load, never on error/retry or during the location check.
const _hint = 'Finding nearby care. This can take up to a minute.';
const _skeleton = Key('facility-list-skeleton');

Facility _f(String id, FacilityType type) => Facility(
  id: id,
  name: 'Place $id',
  type: type,
  specialties: const {Specialty.general},
  lat: 14.59,
  lon: 120.96,
  distanceKm: 0,
  phone: '+63 2 8000 0001',
);

/// Answers each call from [script]; a [Completer] entry stays pending until
/// the test completes it.
class _Scripted implements FacilityRepository {
  _Scripted(this.script);
  final List<Object> script;
  int calls = 0;

  @override
  Future<List<Facility>> findNearby(FacilityQuery query) {
    final step = script[calls++];
    if (step is Completer<List<Facility>>) return step.future;
    if (step is FacilityException) return Future.error(step);
    return Future.value(step as List<Facility>);
  }
}

/// A location service whose permission check never answers.
class _PendingLocation extends FakeLocationService {
  final gate = Completer<LocationStatus>();
  @override
  Future<LocationStatus> status() => gate.future;
}

const _netError = FacilityException(FacilityErrorKind.network, 'x');

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Widget _find(FacilityRepository repo, [LocationService? location]) =>
    MaterialApp(
      theme: AppTheme.light,
      home: FindHospitalPage(
        facilityRepository: repo,
        locationService: location ?? FakeLocationService(),
        tileProvider: StubTileProvider(),
      ),
    );

Widget _call(FacilityRepository repo, [LocationService? location]) =>
    MaterialApp(
      theme: AppTheme.light,
      home: CallDoctorPage(
        facilityRepository: repo,
        locationService: location ?? FakeLocationService(),
        tileProvider: StubTileProvider(),
      ),
    );

void main() {
  setUpAll(loadBundledFonts);

  group('Find a Hospital', () {
    testWidgets('no hint during the location check', (tester) async {
      _phone(tester);
      final location = _PendingLocation();
      final repo = _Scripted([<Facility>[]]);
      await tester.pumpWidget(_find(repo, location));
      await _settle(tester);
      expect(find.text(_hint), findsNothing);
      expect(repo.calls, 0);
      location.gate.complete(LocationStatus.granted);
    });

    testWidgets('hint only while the first load runs', (tester) async {
      _phone(tester);
      final first = Completer<List<Facility>>();
      final repo = _Scripted([first]);
      await tester.pumpWidget(_find(repo));
      await _settle(tester);
      expect(find.text(_hint), findsOneWidget);
      expect(find.byKey(_skeleton), findsOneWidget);
      first.complete([_f('node/1', FacilityType.hospital)]);
      await _settle(tester);
      expect(find.text(_hint), findsNothing);
      expect(find.byKey(_skeleton), findsNothing);
    });

    testWidgets('error: no hint; busy retry: no hint; retry success: none', (
      tester,
    ) async {
      _phone(tester);
      final retry = Completer<List<Facility>>();
      final repo = _Scripted([_netError, retry]);
      await tester.pumpWidget(_find(repo));
      await _settle(tester);
      expect(find.text(_hint), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(find.text(_hint), findsNothing);
      expect(find.byKey(_skeleton), findsNothing);
      retry.complete([_f('node/1', FacilityType.hospital)]);
      await _settle(tester);
      expect(find.text(_hint), findsNothing);
    });

    testWidgets('a second error after retry still shows no hint', (
      tester,
    ) async {
      _phone(tester);
      final repo = _Scripted([_netError, _netError]);
      await tester.pumpWidget(_find(repo));
      await _settle(tester);
      await tester.tap(find.text('Retry'));
      await _settle(tester);
      expect(repo.calls, 2);
      expect(find.text(_hint), findsNothing);
    });

    testWidgets('skeleton height and semantics are unchanged by the hint', (
      tester,
    ) async {
      _phone(tester);
      final handle = tester.ensureSemantics();
      final gate = Completer<List<Facility>>();
      await tester.pumpWidget(_find(_Scripted([gate])));
      await _settle(tester);
      final withHint = tester.getSize(find.byKey(_skeleton));
      expect(
        find.bySemanticsLabel('Loading nearby facilities'),
        findsOneWidget,
      );
      final hintSize = tester.getSize(find.text(_hint));
      // The hint sits outside the skeleton, directly above it.
      expect(
        tester.getRect(find.text(_hint)).bottom,
        lessThanOrEqualTo(tester.getTopLeft(find.byKey(_skeleton)).dy),
      );
      expect(hintSize.height, greaterThan(0));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: SingleChildScrollView(child: FacilityListSkeleton()),
          ),
        ),
      );
      await tester.pump();
      expect(tester.getSize(find.byKey(_skeleton)).height, withHint.height);
      handle.dispose();
      gate.complete(const []);
    });

    testWidgets('large text at 320 wide: hint wraps, no overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final gate = Completer<List<Facility>>();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: FindHospitalPage(
            facilityRepository: _Scripted([gate]),
            locationService: FakeLocationService(),
            tileProvider: StubTileProvider(),
          ),
        ),
      );
      await _settle(tester);
      expect(find.text(_hint), findsOneWidget);
      expect(tester.takeException(), isNull);
      gate.complete(const []);
      await _settle(tester);
    });

    // Characterisation, not a requirement: Expand after an empty result is a
    // fresh network query with an empty list, so the hint shows again.
    testWidgets('Expand after an empty first result shows the hint again', (
      tester,
    ) async {
      _phone(tester);
      final wide = Completer<List<Facility>>();
      final repo = _Scripted([<Facility>[], wide]);
      await tester.pumpWidget(_find(repo));
      await _settle(tester);
      expect(find.text(_hint), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Expand to 30 km'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Expand to 30 km'));
      await tester.pump();
      expect(find.text(_hint), findsOneWidget);
      wide.complete(const []);
      await _settle(tester);
      expect(find.text(_hint), findsNothing);
    });
  });

  group('Call a Doctor', () {
    testWidgets('no hint during the location check', (tester) async {
      _phone(tester);
      final location = _PendingLocation();
      final repo = _Scripted([<Facility>[]]);
      await tester.pumpWidget(_call(repo, location));
      await _settle(tester);
      expect(find.text(_hint), findsNothing);
      expect(repo.calls, 0);
      location.gate.complete(LocationStatus.granted);
    });

    testWidgets('no hint when permission is denied', (tester) async {
      _phone(tester);
      final repo = _Scripted([<Facility>[]]);
      await tester.pumpWidget(
        _call(repo, FakeLocationService(status: LocationStatus.denied)),
      );
      await _settle(tester);
      expect(find.text(_hint), findsNothing);
      expect(repo.calls, 0);
    });

    testWidgets('hint during the first load only', (tester) async {
      _phone(tester);
      final first = Completer<List<Facility>>();
      await tester.pumpWidget(_call(_Scripted([first])));
      await _settle(tester);
      expect(find.text(_hint), findsOneWidget);
      expect(find.byKey(_skeleton), findsOneWidget);
      first.complete([_f('node/11', FacilityType.doctor)]);
      await _settle(tester);
      expect(find.text(_hint), findsNothing);
      expect(find.byKey(const Key('doctors-card')), findsOneWidget);
    });

    testWidgets('error and retry show no hint; empty result shows none', (
      tester,
    ) async {
      _phone(tester);
      final retry = Completer<List<Facility>>();
      final repo = _Scripted([_netError, retry]);
      await tester.pumpWidget(_call(repo));
      await _settle(tester);
      expect(find.text(_hint), findsNothing);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(find.text(_hint), findsNothing);
      expect(find.byKey(_skeleton), findsNothing);
      retry.complete(const []);
      await _settle(tester);
      expect(find.text(_hint), findsNothing);
      expect(find.byKey(const Key('doctors-empty')), findsOneWidget);
    });

    testWidgets('skeleton keeps its single semantics label', (tester) async {
      _phone(tester);
      final handle = tester.ensureSemantics();
      final gate = Completer<List<Facility>>();
      await tester.pumpWidget(_call(_Scripted([gate])));
      await _settle(tester);
      expect(find.bySemanticsLabel('Loading nearby doctors'), findsOneWidget);
      handle.dispose();
      gate.complete(const []);
      await _settle(tester);
    });
  });
}

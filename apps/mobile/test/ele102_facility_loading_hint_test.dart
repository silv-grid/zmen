import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';
import 'package:zmen_mobile/features/doctor/presentation/call_doctor_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/stub_tile_provider.dart';

const _hint = 'Finding nearby care. This can take up to a minute.';

Facility _f(String id, String name, FacilityType type) => Facility(
  id: id,
  name: name,
  type: type,
  specialties: const {Specialty.general},
  lat: 14.59,
  lon: 120.96,
  distanceKm: 0,
  phone: '+63 2 8000 0001',
);

/// First call fails; the retry stays pending until completed.
class _RetryRepo implements FacilityRepository {
  final pending = <Completer<List<Facility>>>[];
  int calls = 0;

  @override
  Future<List<Facility>> findNearby(FacilityQuery query) {
    calls++;
    if (calls == 1) {
      return Future.error(
        const FacilityException(FacilityErrorKind.network, 'x'),
      );
    }
    final c = Completer<List<Facility>>();
    pending.add(c);
    return c.future;
  }
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pumpFor(WidgetTester tester, int ms) async {
  for (var i = 0; i < ms ~/ 50; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Widget _find(FacilityRepository repo) => MaterialApp(
  theme: AppTheme.light,
  home: FindHospitalPage(
    facilityRepository: repo,
    locationService: FakeLocationService(),
    tileProvider: StubTileProvider(),
  ),
);

Widget _call(FacilityRepository repo) => MaterialApp(
  theme: AppTheme.light,
  home: CallDoctorPage(
    facilityRepository: repo,
    locationService: FakeLocationService(),
    tileProvider: StubTileProvider(),
  ),
);

void main() {
  setUpAll(loadBundledFonts);

  testWidgets('Find a Hospital: hint while loading, gone with the results', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      _find(
        FakeFacilityRepository(
          facilities: [_f('node/1', 'Alpha Hospital', FacilityType.hospital)],
          latency: const Duration(milliseconds: 400),
        ),
      ),
    );
    await _pumpFor(tester, 250);
    expect(find.text(_hint), findsOneWidget);
    expect(find.byKey(const Key('facility-list-skeleton')), findsOneWidget);

    await _pumpFor(tester, 800);
    expect(find.text(_hint), findsNothing);
    expect(find.text('Alpha Hospital'), findsWidgets);
  });

  testWidgets('Find a Hospital: no hint on the error card or on retry', (
    tester,
  ) async {
    _phone(tester);
    final repo = _RetryRepo();
    await tester.pumpWidget(_find(repo));
    await _pumpFor(tester, 400);
    expect(find.text(_hint), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    // A retry keeps the error card up with a busy Retry, no skeleton.
    expect(find.text(_hint), findsNothing);
    repo.pending.single.complete(const []);
    await _pumpFor(tester, 400);
  });

  testWidgets('Call a Doctor: hint while loading, gone with the doctors', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      _call(
        FakeFacilityRepository(
          facilities: [_f('node/11', 'Dr. Reyes', FacilityType.doctor)],
          latency: const Duration(milliseconds: 400),
        ),
      ),
    );
    await _pumpFor(tester, 250);
    expect(find.text(_hint), findsOneWidget);
    expect(find.byKey(const Key('facility-list-skeleton')), findsOneWidget);

    await _pumpFor(tester, 800);
    expect(find.text(_hint), findsNothing);
    expect(find.byKey(const Key('doctors-card')), findsOneWidget);
  });

  testWidgets('the hint wraps at large text without overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: CallDoctorPage(
          facilityRepository: FakeFacilityRepository(
            facilities: const [],
            latency: const Duration(seconds: 5),
          ),
          locationService: FakeLocationService(),
          tileProvider: StubTileProvider(),
        ),
      ),
    );
    await _pumpFor(tester, 250);
    expect(find.text(_hint), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _pumpFor(tester, 5200);
  });
}

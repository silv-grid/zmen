import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/location_service.dart';
import 'package:zmen_mobile/features/doctor/presentation/call_doctor_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/location_gate.dart';

import 'helpers/stub_tile_provider.dart';

const _facilities = <Facility>[
  Facility(
    id: 'node/1',
    name: 'Alpha General Hospital',
    type: FacilityType.hospital,
    specialties: {Specialty.general},
    lat: 14.5896,
    lon: 120.9611,
    distanceKm: 0,
    phone: '+63 2 8000 0001',
  ),
  Facility(
    id: 'node/2',
    name: 'Beta Urology Clinic',
    type: FacilityType.clinic,
    specialties: {Specialty.urology},
    lat: 14.6094,
    lon: 121.0073,
    distanceKm: 0,
    phone: '+63 2 8000 0002',
  ),
];

const _doctor = Facility(
  id: 'node/11',
  name: 'Alpha Family Doctor',
  type: FacilityType.doctor,
  specialties: {Specialty.general},
  lat: 14.6000,
  lon: 120.9850,
  distanceKm: 0,
  phone: '+63 2 8000 0011',
);

/// Each call takes the next scripted step: an instant result, an instant
/// failure, or a completer the test resolves by hand. The last step repeats.
class _Script implements FacilityRepository {
  _Script(this.steps);

  final List<Object> steps;
  int calls = 0;
  final queries = <FacilityQuery>[];

  static const ok = 'ok';
  static const fail = FacilityErrorKind.network;

  @override
  Future<List<Facility>> findNearby(FacilityQuery query) {
    final i = calls < steps.length ? calls : steps.length - 1;
    calls++;
    queries.add(query);
    final step = steps[i];
    if (step == ok) return Future.value(_facilities);
    if (step is FacilityErrorKind) {
      return Future.error(FacilityException(step, 't'));
    }
    return (step as Completer<List<Facility>>).future;
  }
}

Finder _card() => find.byKey(const Key('facility-error-card'));
Finder _spinner() => find.descendant(
  of: _card(),
  matching: find.byType(CircularProgressIndicator),
);
Finder _skeleton() => find.byKey(const Key('facility-list-skeleton'));
Finder _cards() => find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('facility-card-') &&
      !(w.key! as ValueKey<String>).value.endsWith('selected'),
);

Future<void> _settle(WidgetTester tester, [int n = 4]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Widget _page(FacilityRepository repo, LocationService location) => MaterialApp(
  theme: AppTheme.light,
  home: FindHospitalPage(
    facilityRepository: repo,
    locationService: location,
    tileProvider: StubTileProvider(),
  ),
);

/// Browse mode, so "Search this area" can run several searches.
Future<void> _browse(WidgetTester tester, FacilityRepository repo) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _page(repo, FakeLocationService(status: LocationStatus.denied)),
  );
  await _settle(tester, 5);
  await tester.tap(find.text('Browse the map instead'));
  await _settle(tester, 3);
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pump();
  await tester.tap(find.text(text));
  await _settle(tester, 3);
}

/// Browse, search OK (results on screen), search again and fail.
Future<_Script> _resultsThenError(
  WidgetTester tester,
  List<Object> after,
) async {
  final repo = _Script([_Script.ok, _Script.fail, ...after]);
  await _browse(tester, repo);
  await _tapText(tester, 'Search this area');
  expect(_cards(), findsNWidgets(2));
  await _tapText(tester, 'Search this area');
  expect(_card(), findsOneWidget);
  expect(_cards(), findsNWidgets(2));
  return repo;
}

class _RetryService extends FakeLocationService {
  final pending = Completer<LocationStatus>();
  int statusCalls = 0;

  @override
  Future<LocationStatus> status() {
    statusCalls++;
    if (statusCalls == 1) return Future.error(TimeoutException('first'));
    return pending.future;
  }
}

void main() {
  group('ELE-90 QA: Find a Hospital with earlier results', () {
    testWidgets('Retry keeps the results and the card with a busy button', (
      tester,
    ) async {
      final slow = Completer<List<Facility>>();
      final repo = await _resultsThenError(tester, [slow]);
      final before = tester.getSize(_card());
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pump();

      expect(repo.calls, 3);
      expect(_card(), findsOneWidget);
      expect(_spinner(), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      expect(_cards(), findsNWidgets(2));
      expect(_skeleton(), findsNothing);
      expect(tester.getSize(_card()), before);
      slow.complete(_facilities);
      await _settle(tester);
    });

    testWidgets('a successful retry removes the card and keeps the list', (
      tester,
    ) async {
      final slow = Completer<List<Facility>>();
      await _resultsThenError(tester, [slow]);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      slow.complete(_facilities);
      await _settle(tester);
      expect(_card(), findsNothing);
      expect(find.text('Retry'), findsNothing);
      expect(_cards(), findsNWidgets(2));
    });

    testWidgets('a failed retry keeps the list and brings Retry back', (
      tester,
    ) async {
      final slow = Completer<List<Facility>>();
      await _resultsThenError(tester, [slow]);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      slow.completeError(
        const FacilityException(FacilityErrorKind.timeout, 't'),
      );
      await _settle(tester);
      expect(_card(), findsOneWidget);
      expect(_spinner(), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Taking too long'), findsOneWidget);
      expect(_cards(), findsNWidgets(2));
    });

    testWidgets('Retry twice in a row issues one request', (tester) async {
      final slow = Completer<List<Facility>>();
      final repo = await _resultsThenError(tester, [slow]);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.tap(_spinner(), warnIfMissed: false);
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('facility-error-card')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(repo.calls, 3);
      slow.complete(_facilities);
      await _settle(tester);
    });

    testWidgets('Search this area after an error clears the card at once', (
      tester,
    ) async {
      final slow = Completer<List<Facility>>();
      final repo = await _resultsThenError(tester, [slow]);
      await tester.ensureVisible(find.text('Search this area'));
      await tester.pump();
      await tester.tap(find.text('Search this area'));
      await tester.pump();
      expect(repo.calls, 3);
      expect(_card(), findsNothing);
      expect(find.text('Retry'), findsNothing);
      expect(_cards(), findsNWidgets(2));
      slow.complete(_facilities);
      await _settle(tester);
      expect(_card(), findsNothing);
      expect(_cards(), findsNWidgets(2));
    });

    testWidgets('the busy button is inert and exposes label and disabled', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final slow = Completer<List<Facility>>();
      await _resultsThenError(tester, [slow]);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      final data = tester
          .getSemantics(
            find.descendant(of: _card(), matching: find.byType(FilledButton)),
          )
          .getSemanticsData();
      // Recorded for the report: what a screen reader gets while busy.
      // ignore: avoid_print
      print(
        'busy button semantics: label="${data.label}" '
        'enabled=${data.flagsCollection.isEnabled} '
        'button=${data.flagsCollection.isButton}',
      );
      expect(
        tester
            .widget<FilledButton>(
              find.descendant(of: _card(), matching: find.byType(FilledButton)),
            )
            .onPressed,
        isNull,
      );
      slow.complete(_facilities);
      await _settle(tester);
      handle.dispose();
    });
  });

  group('ELE-90 QA: Find a Hospital Expand to 30 km', () {
    testWidgets('Expand shows the skeleton at once, no error card', (
      tester,
    ) async {
      final slow = Completer<List<Facility>>();
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final empty = _EmptyThen(slow);
      await tester.pumpWidget(_page(empty, FakeLocationService()));
      await _settle(tester, 5);
      expect(find.text('Expand to 30 km'), findsOneWidget);
      await _tapText(tester, 'Expand to 30 km');
      expect(empty.calls, 2);
      expect(empty.queries.last.radiusKm, 30);
      expect(_skeleton(), findsOneWidget);
      expect(_card(), findsNothing);
      slow.complete(_facilities);
      await _settle(tester);
      expect(_skeleton(), findsNothing);
      expect(_cards(), findsNWidgets(2));
    });
  });

  group('ELE-90 QA: LocationGate busy panel', () {
    testWidgets('Browse the map instead stays visible and tappable', (
      tester,
    ) async {
      final service = _RetryService();
      var browsed = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: LocationGate(
                service: service,
                onBrowseWithoutLocation: () => browsed++,
                grantedBuilder: (context, p) => const Text('granted'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Browse the map instead'), findsOneWidget);
      await tester.tap(find.text('Browse the map instead'));
      await tester.pump();
      // Recorded: Browse is NOT disabled while the retry is running.
      expect(browsed, 1);
      service.pending.complete(LocationStatus.granted);
      await tester.pump();
      await tester.pump();
    });

    testWidgets('Browse during a busy retry on the page does not break it', (
      tester,
    ) async {
      final service = _RetryService();
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_page(_Script([_Script.ok]), service));
      await _settle(tester, 3);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.tap(find.text('Browse the map instead'));
      await _settle(tester, 3);
      expect(find.text('Search this area'), findsOneWidget);
      service.pending.complete(LocationStatus.granted);
      await _settle(tester, 3);
      expect(tester.takeException(), isNull);
      expect(find.text('Search this area'), findsOneWidget);
      expect(find.byKey(const Key('location-permission-panel')), findsNothing);
    });

    testWidgets('the busy panel button is inert and keeps its label', (
      tester,
    ) async {
      final service = _RetryService();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: LocationGate(
              service: service,
              grantedBuilder: (context, p) => const Text('granted'),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('Retry'));
      await tester.pump();
      final button = find.descendant(
        of: find.byKey(const Key('location-permission-panel')),
        matching: find.byType(FilledButton),
      );
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      await tester.tap(button, warnIfMissed: false);
      await tester.pump();
      expect(service.statusCalls, 2);
      service.pending.completeError(TimeoutException('x'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Retry'), findsOneWidget);
      // A third attempt is possible after the failure.
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(service.statusCalls, 3);
    });
  });

  group('ELE-90 QA: Call a Doctor', () {
    testWidgets('a successful retry shows the doctors and drops the card', (
      tester,
    ) async {
      final slow = Completer<List<Facility>>();
      final repo = _Script([_Script.fail, slow]);
      tester.view.physicalSize = const Size(393, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CallDoctorPage(
            facilityRepository: repo,
            locationService: FakeLocationService(),
            tileProvider: StubTileProvider(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_card(), findsOneWidget);
      final before = tester.getSize(_card());
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(_spinner(), findsOneWidget);
      expect(_skeleton(), findsNothing);
      expect(tester.getSize(_card()), before);
      slow.complete(const [_doctor]);
      await tester.pumpAndSettle();
      expect(_card(), findsNothing);
      expect(find.byKey(const Key('doctor-row-node/11')), findsOneWidget);
      expect(find.byKey(const Key('dialer-button')), findsWidgets);
    });
  });
}

/// First call: no facilities (so Expand shows); second waits on [second].
class _EmptyThen implements FacilityRepository {
  _EmptyThen(this.second);

  final Completer<List<Facility>> second;
  int calls = 0;
  final queries = <FacilityQuery>[];

  @override
  Future<List<Facility>> findNearby(FacilityQuery query) {
    calls++;
    queries.add(query);
    return calls == 1 ? Future.value(const []) : second.future;
  }
}

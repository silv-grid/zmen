import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/data/models/risk_level.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_relevance.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/location_service.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';

import 'helpers/stub_tile_provider.dart';

// Spread over the map card at the opening zoom (zoom 12, about 37 m per dp),
// clear of each other and of the location chip and the recenter button, so
// every marker is visible and tappable.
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
    address: '1 Alpha Street, Manila',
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
  Facility(
    id: 'node/3',
    name: 'Gamma Fertility Center',
    type: FacilityType.clinic,
    specialties: {Specialty.fertility},
    lat: 14.6094,
    lon: 120.9611,
    distanceKm: 0,
  ),
  Facility(
    id: 'node/4',
    name: 'Delta Doctor Office',
    type: FacilityType.doctor,
    specialties: {Specialty.urology},
    lat: 14.5863,
    lon: 120.9875,
    distanceKm: 0,
    phone: '+63 2 8000 0004',
  ),
];

final _marker = find.byKey(const ValueKey('map-marker-facility'));

Finder _inSheet(String text) => find.descendant(
  of: find.byType(HospitalDetailsSheet),
  matching: find.text(text),
);

Finder _cardOf(String id) => find.byKey(Key('facility-card-$id'));

Finder _selectedMark(String id) => find.descendant(
  of: _cardOf(id),
  matching: find.byKey(const Key('facility-card-selected')),
);

/// The facility ids behind every card and every marker, in order.
List<String> _ids(Finder f, String prefix) => [
  for (final w in f.evaluate())
    (w.widget.key! as ValueKey<String>).value.substring(prefix.length),
];

Finder get _cards => find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('facility-card-') &&
      !(w.key! as ValueKey<String>).value.endsWith('selected'),
);

Finder get _markers => find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('facility-marker-'),
);

LatLng _center(WidgetTester tester) =>
    MapCamera.of(tester.element(find.byType(TileLayer))).center;

Widget _page({
  ScreeningContext? screening,
  FacilityRepository? repo,
  LocationService? location,
  void Function(Facility)? onCall,
  void Function(Facility)? onDirections,
}) => MaterialApp(
  theme: AppTheme.light,
  home: FindHospitalPage(
    facilityRepository: repo ?? FakeFacilityRepository(facilities: _facilities),
    locationService: location ?? FakeLocationService(),
    tileProvider: StubTileProvider(),
    screeningContext: screening,
    onCall: onCall,
    onDirections: onDirections,
  ),
);

Future<void> _load(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(page);
  // Gate status check, position fix, then the facility fetch.
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The chip row scrolls sideways (Fertility is cut off at phone width).
Future<void> _tapChip(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pump();
  await tester.tap(find.text(label));
}

/// Succeeds or fails per call, in order; the last outcome repeats.
class _ScriptedRepo implements FacilityRepository {
  _ScriptedRepo(this.outcomes);

  /// Null means success.
  final List<FacilityErrorKind?> outcomes;
  final queries = <FacilityQuery>[];

  @override
  Future<List<Facility>> findNearby(FacilityQuery query) async {
    final i = queries.length < outcomes.length
        ? queries.length
        : outcomes.length - 1;
    queries.add(query);
    final kind = outcomes[i];
    if (kind != null) throw FacilityException(kind, 'test');
    return _facilities;
  }
}

/// The first call fails; later calls wait on [pending] (the Nth completer).
class _PendingRetryRepo implements FacilityRepository {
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

Future<void> _browse(WidgetTester tester, FacilityRepository repo) async {
  await _load(
    tester,
    _page(
      repo: repo,
      location: FakeLocationService(status: LocationStatus.denied),
    ),
  );
  await tester.tap(find.text('Browse the map instead'));
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pump();
  await tester.tap(find.text(text));
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('shows the header, search field and the four chips', (
    tester,
  ) async {
    await _load(tester, _page());
    expect(find.text('Find A Hospital'), findsOneWidget);
    expect(find.text('Search facility name...'), findsOneWidget);
    for (final label in [
      'All Nearby',
      'Urology',
      'General Hospital',
      'Fertility',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('All Nearby is selected by default and shows every marker', (
    tester,
  ) async {
    await _load(tester, _page());
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(_marker, findsNWidgets(4));
  });

  testWidgets('a screening context picks the starting chip', (tester) async {
    await _load(
      tester,
      _page(
        screening: const ScreeningContext(
          risk: RiskLevel.high,
          phAbnormal: true,
          concentrationAbnormal: false,
        ),
      ),
    );
    // High risk starts on Urology: node/2 and node/4.
    expect(_ids(_markers, 'facility-marker-').toSet(), {'node/2', 'node/4'});
    expect(find.text('2 found'), findsOneWidget);
  });

  group('preselected chip (ELE-53)', () {
    const bph = ScreeningContext(
      risk: RiskLevel.high,
      phAbnormal: true,
      concentrationAbnormal: true,
    );
    const lowConcentration = ScreeningContext(
      risk: RiskLevel.low,
      phAbnormal: false,
      concentrationAbnormal: true,
    );
    const normal = ScreeningContext(
      risk: RiskLevel.low,
      phAbnormal: false,
      concentrationAbnormal: false,
    );

    Set<String> ids() => _ids(_markers, 'facility-marker-').toSet();

    testWidgets('BPH preselects Urology', (tester) async {
      await _load(tester, _page(screening: bph));
      expect(ids(), {'node/2', 'node/4'});
    });

    testWidgets('low concentration preselects Fertility', (tester) async {
      await _load(tester, _page(screening: lowConcentration));
      expect(ids(), {'node/3'});
      expect(find.text('1 found'), findsOneWidget);
    });

    testWidgets('a normal result preselects All Nearby', (tester) async {
      await _load(tester, _page(screening: normal));
      expect(_marker, findsNWidgets(4));
    });

    testWidgets('no context preselects All Nearby', (tester) async {
      await _load(tester, _page());
      expect(_marker, findsNWidgets(4));
    });

    testWidgets('the user can leave a Urology preselection', (tester) async {
      final repo = FakeFacilityRepository(facilities: _facilities);
      await _load(tester, _page(repo: repo, screening: bph));
      expect(ids(), {'node/2', 'node/4'});

      await _tapChip(tester, 'Fertility');
      await tester.pump();
      expect(ids(), {'node/3'});

      await _tapChip(tester, 'All Nearby');
      await tester.pump();
      expect(_marker, findsNWidgets(4));
      expect(repo.callCount, 1);
    });

    testWidgets('the user can leave a Fertility preselection', (tester) async {
      await _load(tester, _page(screening: lowConcentration));
      expect(ids(), {'node/3'});

      await _tapChip(tester, 'Urology');
      await tester.pump();
      expect(ids(), {'node/2', 'node/4'});
    });
  });

  testWidgets('chips filter markers on the client without a refetch', (
    tester,
  ) async {
    final repo = FakeFacilityRepository(facilities: _facilities);
    await _load(tester, _page(repo: repo));
    expect(repo.callCount, 1);

    await _tapChip(tester, 'Urology');
    await tester.pump();
    expect(_marker, findsNWidgets(2));

    await _tapChip(tester, 'General Hospital');
    await tester.pump();
    expect(_marker, findsNWidgets(1));

    await _tapChip(tester, 'Fertility');
    await tester.pump();
    expect(_marker, findsNWidgets(1));

    await _tapChip(tester, 'All Nearby');
    await tester.pump();
    expect(_marker, findsNWidgets(4));
    expect(repo.callCount, 1);
  });

  testWidgets('search filters markers by name and combines with the chip', (
    tester,
  ) async {
    await _load(tester, _page());
    await tester.enterText(find.byType(TextField), 'beta');
    await tester.pump();
    expect(_marker, findsNWidgets(1));

    await _tapChip(tester, 'Fertility');
    await tester.pump();
    expect(_marker, findsNothing);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(_marker, findsNWidgets(1));
  });

  testWidgets('tiles use OSM, the Zmen user agent and show attribution', (
    tester,
  ) async {
    await _load(tester, _page());
    final layer = tester.widget<TileLayer>(find.byType(TileLayer));
    expect(layer.urlTemplate, 'https://tile.openstreetmap.org/{z}/{x}/{y}.png');
    // flutter_map folds userAgentPackageName into the provider's headers.
    expect(
      layer.tileProvider.headers['User-Agent'],
      'flutter_map (health.zmen.zmen_mobile)',
    );
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
  });

  testWidgets('filter chips are 13 pt, medium when selected, 32 dp tall', (
    tester,
  ) async {
    await _load(tester, _page());
    final selected = tester.widget<Text>(find.text('All Nearby'));
    final other = tester.widget<Text>(find.text('Urology'));
    expect(selected.style?.fontSize, 13);
    expect(selected.style?.fontWeight, FontWeight.w500);
    expect(other.style?.fontSize, 13);
    expect(other.style?.fontWeight, FontWeight.w400);
    final pill = find.ancestor(
      of: find.text('Urology'),
      matching: find.byType(DecoratedBox),
    );
    expect(tester.getSize(pill.first).height, 32);
  });

  testWidgets('the attribution is inset 8 dp and translucent', (tester) async {
    await _load(tester, _page());
    final card = tester.getRect(find.byKey(const Key('facility-map')));
    final label = tester.getRect(find.text('© OpenStreetMap contributors'));
    final box = find.ancestor(
      of: find.text('© OpenStreetMap contributors'),
      matching: find.byType(DecoratedBox),
    );
    final boxRect = tester.getRect(box.first);
    expect(boxRect.left - card.left, 8);
    expect(card.bottom - boxRect.bottom, 8);
    expect(label.left, greaterThan(boxRect.left));
    final decoration =
        tester.widget<DecoratedBox>(box.first).decoration as BoxDecoration;
    expect(decoration.color!.a, lessThan(1));
    expect(decoration.borderRadius, isNotNull);
  });

  testWidgets('shows the user marker, location chip and recenter button', (
    tester,
  ) async {
    await _load(tester, _page());
    expect(find.byKey(const ValueKey('map-marker-user')), findsOneWidget);
    expect(find.text('Location enabled • Near you'), findsOneWidget);
    expect(find.byTooltip('Recenter map'), findsOneWidget);
  });

  testWidgets('recenter moves the camera back to the user', (tester) async {
    await _load(tester, _page());
    final map = find.byType(FlutterMap);
    await tester.drag(map, const Offset(-120, 0));
    await tester.pump(const Duration(milliseconds: 100));
    final before = MapCamera.of(tester.element(find.byType(TileLayer))).center;
    expect((before.longitude - 120.9842).abs(), greaterThan(0.001));

    await tester.tap(find.byTooltip('Recenter map'));
    await tester.pump(const Duration(milliseconds: 100));
    final after = MapCamera.of(tester.element(find.byType(TileLayer))).center;
    expect(after.latitude, closeTo(14.5995, 1e-6));
    expect(after.longitude, closeTo(120.9842, 1e-6));
  });

  testWidgets('marker tap opens the details sheet and selects the marker', (
    tester,
  ) async {
    await _load(tester, _page());
    await tester.tap(find.byKey(const Key('facility-marker-node/1')));
    await tester.pumpAndSettle();
    expect(_inSheet('Alpha General Hospital'), findsOneWidget);
    expect(_inSheet('Hospital'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(HospitalDetailsSheet),
        matching: find.textContaining('km'),
      ),
      findsOneWidget,
    );
    expect(_inSheet('1 Alpha Street, Manila'), findsOneWidget);
    expect(_inSheet('Call'), findsOneWidget);
    expect(_inSheet('Directions'), findsOneWidget);
  });

  testWidgets('the sheet hides Call when the facility has no phone', (
    tester,
  ) async {
    await _load(tester, _page());
    await tester.tap(find.byKey(const Key('facility-marker-node/3')));
    await tester.pumpAndSettle();
    expect(_inSheet('Gamma Fertility Center'), findsOneWidget);
    expect(_inSheet('Call'), findsNothing);
    expect(_inSheet('Directions'), findsOneWidget);
  });

  testWidgets('Call and Directions pass the facility to the callbacks', (
    tester,
  ) async {
    final called = <String>[];
    final directed = <String>[];
    await _load(
      tester,
      _page(
        onCall: (f) => called.add(f.id),
        onDirections: (f) => directed.add(f.id),
      ),
    );
    await tester.tap(find.byKey(const Key('facility-marker-node/2')));
    await tester.pumpAndSettle();
    await tester.tap(_inSheet('Call'));
    await tester.pump();
    await tester.tap(_inSheet('Directions'));
    await tester.pump();
    expect(called, ['node/2']);
    expect(directed, ['node/2']);
  });

  testWidgets('a facility marker is selected while its sheet is open', (
    tester,
  ) async {
    await _load(tester, _page());
    await tester.tap(find.byKey(const Key('facility-marker-node/1')));
    await tester.pumpAndSettle();
    final selected = tester
        .widgetList<MapMarker>(find.byType(MapMarker))
        .where((m) => m.selected);
    expect(selected, hasLength(1));
  });

  // ELE-52 flipped this: the browse button now exists (contract §4, ELE-7).
  testWidgets('denied location shows the panel with the browse button', (
    tester,
  ) async {
    await _load(
      tester,
      _page(location: FakeLocationService(status: LocationStatus.denied)),
    );
    expect(find.byKey(const Key('location-permission-panel')), findsOneWidget);
    expect(find.text('Browse the map instead'), findsOneWidget);
    expect(find.byType(FlutterMap), findsNothing);
    // There is no dialer footer on this panel.
    expect(find.text('Open phone dialer'), findsNothing);
    expect(find.byKey(const Key('dialer-button')), findsNothing);
  });

  testWidgets('fetches once at the user position', (tester) async {
    final repo = FakeFacilityRepository(facilities: _facilities);
    await _load(tester, _page(repo: repo));
    expect(repo.callCount, 1);
    expect(repo.lastQuery!.lat, closeTo(14.5995, 1e-6));
    expect(repo.lastQuery!.lon, closeTo(120.9842, 1e-6));
  });

  group('Nearby Centers list (ELE-51)', () {
    testWidgets('header, count chip and the static sort label', (tester) async {
      await _load(tester, _page());
      expect(find.text('Nearby Centers'), findsOneWidget);
      expect(find.text('Verified Centers'), findsNothing);
      expect(find.text('4 found'), findsOneWidget);
      expect(find.text('Sorted by distance'), findsOneWidget);
    });

    testWidgets('cards show name, distance in km and category', (tester) async {
      await _load(tester, _page());
      final card = _cardOf('node/1');
      expect(card, findsOneWidget);
      expect(
        find.descendant(
          of: card,
          matching: find.text('Alpha General Hospital'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.textContaining(' km')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('Hospital')),
        findsOneWidget,
      );
      expect(find.textContaining(' mi'), findsNothing);
    });

    testWidgets('Call is hidden on a card without a phone', (tester) async {
      await _load(tester, _page());
      expect(
        find.descendant(of: _cardOf('node/3'), matching: find.text('Call')),
        findsNothing,
      );
      expect(
        find.descendant(of: _cardOf('node/1'), matching: find.text('Call')),
        findsOneWidget,
      );
    });

    testWidgets('cards are sorted by distance', (tester) async {
      await _load(tester, _page());
      final distances = [
        for (final id in _ids(_cards, 'facility-card-'))
          _facilities.firstWhere((f) => f.id == id),
      ];
      // The page asks the repository, which sorts by haversine distance.
      final repo = FakeFacilityRepository(facilities: _facilities);
      final sorted = await repo.findNearby(
        FacilityQuery(lat: 14.5995, lon: 120.9842, radiusKm: 15),
      );
      expect(distances.map((f) => f.id), sorted.map((f) => f.id));
    });

    for (final (chip, count) in const [
      ('All Nearby', 4),
      ('Urology', 2),
      ('General Hospital', 1),
      ('Fertility', 1),
    ]) {
      testWidgets('list and markers match for the $chip chip', (tester) async {
        await _load(tester, _page());
        await _tapChip(tester, chip);
        await tester.pump();
        final cardIds = _ids(_cards, 'facility-card-');
        final markerIds = _ids(_markers, 'facility-marker-');
        expect(cardIds, hasLength(count));
        expect(markerIds.toSet(), cardIds.toSet());
        expect(find.text('$count found'), findsOneWidget);
      });
    }

    testWidgets('list, markers and count follow the search field', (
      tester,
    ) async {
      await _load(tester, _page());
      await tester.enterText(find.byType(TextField), 'beta');
      await tester.pump();
      expect(_ids(_cards, 'facility-card-'), ['node/2']);
      expect(_ids(_markers, 'facility-marker-'), ['node/2']);
      expect(find.text('1 found'), findsOneWidget);
    });

    testWidgets('the footer InfoNote is shown', (tester) async {
      await _load(tester, _page());
      await tester.scrollUntilVisible(
        find.byType(InfoNote),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text(
          'Facility listings come from OpenStreetMap and may be incomplete. '
          'Always confirm details with the facility. '
          'Screening support only, not a diagnosis.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('tapping a card selects it and centers the map on it', (
      tester,
    ) async {
      await _load(tester, _page());
      await tester.ensureVisible(_cardOf('node/2'));
      await tester.pump();
      // Top-left of the card (the type icon), clear of the buttons, which fill
      // the card centre when they stack.
      await tester.tapAt(
        tester.getTopLeft(_cardOf('node/2')) + const Offset(30, 30),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(_selectedMark('node/2'), findsOneWidget);
      expect(find.byType(HospitalDetailsSheet), findsNothing);
      expect(_center(tester).latitude, closeTo(14.6094, 1e-6));
      expect(_center(tester).longitude, closeTo(121.0073, 1e-6));
      final selected = tester
          .widgetList<MapMarker>(find.byType(MapMarker))
          .where((m) => m.selected);
      expect(selected, hasLength(1));
    });

    testWidgets('tapping a marker highlights and scrolls to its card', (
      tester,
    ) async {
      await _load(tester, _page());
      final scroll = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scroll.position.pixels, 0);
      // The farthest card is last in the list and starts below the fold.
      final lastId = _ids(_cards, 'facility-card-').last;
      expect(tester.getRect(_cardOf(lastId)).top, greaterThanOrEqualTo(852));

      await tester.tap(find.byKey(Key('facility-marker-$lastId')));
      await tester.pumpAndSettle();
      expect(_selectedMark(lastId), findsOneWidget);
      expect(find.byType(HospitalDetailsSheet), findsOneWidget);
      // Close the sheet; the card stays selected and scrolled into view.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byType(HospitalDetailsSheet), findsNothing);
      expect(_selectedMark(lastId), findsOneWidget);
      expect(scroll.position.pixels, greaterThan(0));
      final rect = tester.getRect(_cardOf(lastId));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(852));
    });

    testWidgets('selection is cleared when the facility leaves the list', (
      tester,
    ) async {
      await _load(tester, _page());
      await tester.ensureVisible(_cardOf('node/2'));
      await tester.pump();
      // Top-left of the card (the type icon), clear of the buttons, which fill
      // the card centre when they stack.
      await tester.tapAt(
        tester.getTopLeft(_cardOf('node/2')) + const Offset(30, 30),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(_selectedMark('node/2'), findsOneWidget);
      await _tapChip(tester, 'Fertility');
      await tester.pump();
      expect(find.byKey(const Key('facility-card-selected')), findsNothing);
      await _tapChip(tester, 'All Nearby');
      await tester.pump();
      expect(find.byKey(const Key('facility-card-selected')), findsNothing);
    });

    testWidgets('a vertical drag on the map pans the map, not the page', (
      tester,
    ) async {
      await _load(tester, _page());
      final scroll = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      final before = _center(tester);
      await tester.drag(find.byType(FlutterMap), const Offset(0, -100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(scroll.position.pixels, 0);
      expect(_center(tester).latitude, isNot(closeTo(before.latitude, 1e-4)));
    });
  });

  group('browse mode, empty and error states (ELE-52)', () {
    testWidgets('browse opens Metro Manila with no user marker, no fetch', (
      tester,
    ) async {
      final repo = FakeFacilityRepository(facilities: _facilities);
      await _browse(tester, repo);
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.byKey(const Key('location-permission-panel')), findsNothing);
      expect(_center(tester).latitude, closeTo(14.5995, 1e-3));
      expect(_center(tester).longitude, closeTo(120.9842, 1e-3));
      expect(find.byKey(const ValueKey('map-marker-user')), findsNothing);
      expect(find.byTooltip('Recenter map'), findsNothing);
      expect(find.text('Browsing map • Metro Manila'), findsOneWidget);
      expect(find.text('Search this area'), findsOneWidget);
      expect(
        find.text('Move the map, then tap Search this area.'),
        findsOneWidget,
      );
      expect(repo.callCount, 0);
      expect(_cards, findsNothing);
    });

    testWidgets('Search this area fetches at the map center, once per tap', (
      tester,
    ) async {
      final repo = FakeFacilityRepository(facilities: _facilities);
      await _browse(tester, repo);
      await tester.drag(find.byType(FlutterMap), const Offset(-100, 0));
      await tester.pump(const Duration(milliseconds: 100));
      final center = _center(tester);
      await _tapText(tester, 'Search this area');
      expect(repo.callCount, 1);
      expect(repo.lastQuery!.lat, closeTo(center.latitude, 1e-6));
      expect(repo.lastQuery!.lon, closeTo(center.longitude, 1e-6));
      expect(repo.lastQuery!.radiusKm, 15);
      expect(
        find.text('Move the map, then tap Search this area.'),
        findsNothing,
      );
      expect(
        find.text('Distances are measured from the searched area.'),
        findsOneWidget,
      );
      expect(_ids(_cards, 'facility-card-'), isNotEmpty);
      expect(
        _ids(_cards, 'facility-card-'),
        _ids(_markers, 'facility-marker-'),
      );
      await _tapText(tester, 'Search this area');
      expect(repo.callCount, 2);
    });

    testWidgets('the locate icon leaves browse and returns to the gate', (
      tester,
    ) async {
      await _browse(tester, FakeFacilityRepository(facilities: _facilities));
      await tester.tap(find.byTooltip('Use my location'));
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(
        find.byKey(const Key('location-permission-panel')),
        findsOneWidget,
      );
      expect(find.text('Search this area'), findsNothing);
    });

    for (final (kind, title, body) in const [
      (
        FacilityErrorKind.network,
        "You're offline",
        'Check your connection and try again.',
      ),
      (
        FacilityErrorKind.timeout,
        'Taking too long',
        'The facility search timed out.',
      ),
      (
        FacilityErrorKind.rateLimited,
        'Busy, try again in a minute',
        'The facility service is busy.',
      ),
      (
        FacilityErrorKind.serverError,
        "Couldn't load facilities",
        'Something went wrong. Please try again.',
      ),
      (
        FacilityErrorKind.badResponse,
        "Couldn't load facilities",
        'Something went wrong. Please try again.',
      ),
    ]) {
      testWidgets('a ${kind.name} error shows its message and Retry', (
        tester,
      ) async {
        final repo = FakeFacilityRepository.failing(kind);
        await _load(tester, _page(repo: repo));
        expect(find.byKey(const Key('facility-error-card')), findsOneWidget);
        expect(find.text(title), findsOneWidget);
        expect(find.text(body), findsOneWidget);
        expect(_cards, findsNothing);
        expect(repo.callCount, 1);
        await _tapText(tester, 'Retry');
        expect(repo.callCount, 2);
        expect(find.byKey(const Key('facility-error-card')), findsOneWidget);
      });
    }

    testWidgets('Retry recovers and clears the error card', (tester) async {
      final repo = _ScriptedRepo([FacilityErrorKind.network, null]);
      await _load(tester, _page(repo: repo));
      expect(find.byKey(const Key('facility-error-card')), findsOneWidget);
      await _tapText(tester, 'Retry');
      expect(find.byKey(const Key('facility-error-card')), findsNothing);
      expect(_cards, findsNWidgets(4));
    });

    group('ELE-90 busy retry', () {
      Finder card() => find.byKey(const Key('facility-error-card'));
      Finder spinner() => find.descendant(
        of: card(),
        matching: find.byType(CircularProgressIndicator),
      );

      Future<_PendingRetryRepo> loadFailed(WidgetTester tester) async {
        final repo = _PendingRetryRepo();
        await _load(tester, _page(repo: repo));
        expect(card(), findsOneWidget);
        return repo;
      }

      testWidgets('Retry keeps the card, same size, with a busy button', (
        tester,
      ) async {
        final repo = await loadFailed(tester);
        final before = tester.getSize(card());
        await _tapText(tester, 'Retry');
        expect(repo.calls, 2);
        expect(card(), findsOneWidget);
        expect(spinner(), findsOneWidget);
        expect(find.text('Retry'), findsNothing);
        expect(find.byKey(const Key('facility-list-skeleton')), findsNothing);
        expect(tester.getSize(card()), before);
      });

      testWidgets('a second tap during the retry does nothing', (tester) async {
        final repo = await loadFailed(tester);
        await _tapText(tester, 'Retry');
        await tester.tap(spinner(), warnIfMissed: false);
        await tester.pump();
        expect(repo.calls, 2);
      });

      testWidgets('the result replaces the busy card', (tester) async {
        final repo = await loadFailed(tester);
        await _tapText(tester, 'Retry');
        repo.pending.single.complete(_facilities);
        await tester.pump();
        await tester.pump();
        expect(card(), findsNothing);
        expect(_cards, findsNWidgets(4));
      });

      testWidgets('a failed retry brings the Retry button back', (
        tester,
      ) async {
        final repo = await loadFailed(tester);
        await _tapText(tester, 'Retry');
        repo.pending.single.completeError(
          const FacilityException(FacilityErrorKind.timeout, 't'),
        );
        await tester.pump();
        await tester.pump();
        expect(card(), findsOneWidget);
        expect(spinner(), findsNothing);
        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('Taking too long'), findsOneWidget);
      });
    });

    testWidgets('a refresh error keeps the results and shows a notice', (
      tester,
    ) async {
      final repo = _ScriptedRepo([null, FacilityErrorKind.timeout]);
      await _browse(tester, repo);
      await _tapText(tester, 'Search this area');
      expect(_cards, findsNWidgets(4));
      await _tapText(tester, 'Search this area');
      // Earlier data is visible: a compact notice with Retry, not the card.
      expect(find.byKey(const Key('facility-error-card')), findsNothing);
      expect(find.byKey(const Key('app-notice-error')), findsOneWidget);
      expect(find.text('The facility search timed out.'), findsOneWidget);
      expect(_cards, findsNWidgets(4));
      expect(_markers, findsNWidgets(4));
    });

    testWidgets('the notice Retry refetches, keeps the results and recovers', (
      tester,
    ) async {
      final repo = _ScriptedRepo([null, FacilityErrorKind.network, null]);
      await _browse(tester, repo);
      await _tapText(tester, 'Search this area');
      await _tapText(tester, 'Search this area');
      expect(find.byKey(const Key('app-notice-error')), findsOneWidget);
      expect(repo.queries, hasLength(2));

      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.widgetWithText(SnackBarAction, 'Retry'));
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(repo.queries, hasLength(3));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('app-notice-error')), findsNothing);
      expect(find.byKey(const Key('facility-error-card')), findsNothing);
      expect(_cards, findsNWidgets(4));
    });

    testWidgets('a repeated failure shows one notice, not a stack', (
      tester,
    ) async {
      final repo = _ScriptedRepo([null, FacilityErrorKind.network]);
      await _browse(tester, repo);
      await _tapText(tester, 'Search this area');
      await _tapText(tester, 'Search this area');
      await _tapText(tester, 'Search this area');
      expect(find.byKey(const Key('app-notice-error')), findsOneWidget);
    });

    testWidgets('leaving the page hides its notice', (tester) async {
      final repo = _ScriptedRepo([null, FacilityErrorKind.network]);
      await _browse(tester, repo);
      await _tapText(tester, 'Search this area');
      await _tapText(tester, 'Search this area');
      expect(find.byKey(const Key('app-notice-error')), findsOneWidget);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('app-notice-error')), findsNothing);
    });

    testWidgets('a query with no facilities shows the 15 km card', (
      tester,
    ) async {
      final repo = FakeFacilityRepository.empty();
      await _load(tester, _page(repo: repo));
      expect(find.byKey(const Key('facility-empty-card')), findsOneWidget);
      expect(find.text('No facilities found within 15 km'), findsOneWidget);
      expect(find.text('Try a wider search or move the map.'), findsOneWidget);
      expect(find.text('Show all nearby'), findsNothing);
      await _tapText(tester, 'Expand to 30 km');
      expect(repo.callCount, 2);
      expect(repo.lastQuery!.radiusKm, 30);
      expect(find.text('No facilities found within 30 km'), findsOneWidget);
      expect(find.text('Expand to 30 km'), findsNothing);
    });

    testWidgets('a chip with no matches offers Show all nearby, no refetch', (
      tester,
    ) async {
      final repo = FakeFacilityRepository(facilities: [_facilities[0]]);
      await _load(tester, _page(repo: repo));
      await _tapChip(tester, 'Urology');
      await tester.pump();
      expect(find.byKey(const Key('facility-empty-card')), findsOneWidget);
      expect(find.text('No matching facilities within 15 km'), findsOneWidget);
      expect(
        find.text('Try another facility type or clear your search.'),
        findsOneWidget,
      );
      await _tapText(tester, 'Show all nearby');
      expect(find.byKey(const Key('facility-empty-card')), findsNothing);
      expect(_cards, findsNWidgets(1));
      expect(repo.callCount, 1);
    });

    testWidgets('Show all nearby also clears the search text', (tester) async {
      await _load(tester, _page());
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump();
      expect(find.text('No matching facilities within 15 km'), findsOneWidget);
      await _tapText(tester, 'Show all nearby');
      expect(_cards, findsNWidgets(4));
      expect(find.widgetWithText(TextField, 'zzz'), findsNothing);
    });

    testWidgets('Expand to 30 km refetches at the same position', (
      tester,
    ) async {
      final repo = FakeFacilityRepository(facilities: [_facilities[0]]);
      await _load(tester, _page(repo: repo));
      await _tapChip(tester, 'Urology');
      await tester.pump();
      await _tapText(tester, 'Expand to 30 km');
      expect(repo.callCount, 2);
      expect(repo.lastQuery!.radiusKm, 30);
      expect(repo.lastQuery!.lat, closeTo(14.5995, 1e-6));
      expect(find.text('No matching facilities within 30 km'), findsOneWidget);
      expect(find.text('Expand to 30 km'), findsNothing);
    });

    testWidgets('a slow fetch shows skeleton cards, then the list', (
      tester,
    ) async {
      final repo = FakeFacilityRepository(
        facilities: _facilities,
        latency: const Duration(milliseconds: 500),
      );
      await _load(tester, _page(repo: repo));
      expect(find.byKey(const Key('facility-list-skeleton')), findsOneWidget);
      expect(_cards, findsNothing);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const Key('facility-list-skeleton')), findsNothing);
      expect(_cards, findsNWidgets(4));
    });
  });

  group('ELE-82 junk phone', () {
    const junk = Facility(
      id: 'node/5',
      name: 'Junk Phone Clinic',
      type: FacilityType.clinic,
      specialties: {Specialty.general},
      lat: 14.5896,
      lon: 120.9611,
      distanceKm: 0,
      phone: 'n/a',
    );

    testWidgets('the sheet hides Call when the phone is not dialable', (
      tester,
    ) async {
      await _load(
        tester,
        _page(repo: FakeFacilityRepository(facilities: [junk])),
      );
      await tester.tap(find.byKey(const Key('facility-marker-node/5')));
      await tester.pumpAndSettle();
      expect(_inSheet('Junk Phone Clinic'), findsOneWidget);
      expect(_inSheet('Call'), findsNothing);
      expect(_inSheet('Directions'), findsOneWidget);
    });

    testWidgets('the list card hides Call when the phone is not dialable', (
      tester,
    ) async {
      await _load(
        tester,
        _page(repo: FakeFacilityRepository(facilities: [junk])),
      );
      expect(_cardOf('node/5'), findsOneWidget);
      expect(
        find.descendant(of: _cardOf('node/5'), matching: find.text('Call')),
        findsNothing,
      );
    });
  });
}

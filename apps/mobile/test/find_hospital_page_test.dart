import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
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

Widget _page({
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
    expect(find.text('Alpha General Hospital'), findsOneWidget);
    expect(find.text('Hospital'), findsOneWidget);
    expect(find.text('1 Alpha Street, Manila'), findsOneWidget);
    expect(find.textContaining('km'), findsOneWidget);
    expect(find.text('Call'), findsOneWidget);
    expect(find.text('Directions'), findsOneWidget);
  });

  testWidgets('the sheet hides Call when the facility has no phone', (
    tester,
  ) async {
    await _load(tester, _page());
    await tester.tap(find.byKey(const Key('facility-marker-node/3')));
    await tester.pumpAndSettle();
    expect(find.text('Gamma Fertility Center'), findsOneWidget);
    expect(find.text('Call'), findsNothing);
    expect(find.text('Directions'), findsOneWidget);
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
    await tester.tap(find.text('Call'));
    await tester.pump();
    await tester.tap(find.text('Directions'));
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

  testWidgets('denied location shows the panel and no browse button', (
    tester,
  ) async {
    await _load(
      tester,
      _page(location: FakeLocationService(status: LocationStatus.denied)),
    );
    expect(find.byKey(const Key('location-permission-panel')), findsOneWidget);
    expect(find.text('Browse the map instead'), findsNothing);
    expect(find.byType(FlutterMap), findsNothing);
  });

  testWidgets('fetches once at the user position', (tester) async {
    final repo = FakeFacilityRepository(facilities: _facilities);
    await _load(tester, _page(repo: repo));
    expect(repo.callCount, 1);
    expect(repo.lastQuery!.lat, closeTo(14.5995, 1e-6));
    expect(repo.lastQuery!.lon, closeTo(120.9842, 1e-6));
  });
}

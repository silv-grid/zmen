// ELE-98 QA: skeleton shapes vs loaded content, retry, dialer, reduced motion.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';
import 'package:zmen_mobile/features/doctor/presentation/call_doctor_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/facility_list.dart';
import 'package:zmen_mobile/features/doctor/presentation/facility_skeletons.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/stub_tile_provider.dart';

Facility _f(String id, String name, FacilityType type, double lat) => Facility(
  id: id,
  name: name,
  type: type,
  specialties: const {Specialty.general},
  lat: lat,
  lon: 120.9611,
  distanceKm: 0,
  phone: '+63 2 8000 0001',
);

final _hospitals = [
  _f('node/1', 'Alpha Hospital', FacilityType.hospital, 14.5896),
  _f('node/2', 'Beta Hospital', FacilityType.hospital, 14.5996),
  _f('node/3', 'Gamma Hospital', FacilityType.hospital, 14.6096),
];
final _doctors = [
  _f('node/11', 'Dr. Reyes', FacilityType.doctor, 14.5896),
  _f('node/12', 'Dr. Cruz', FacilityType.doctor, 14.5996),
  _f('node/13', 'Dr. Lim', FacilityType.doctor, 14.6096),
];

/// First call fails, the retry stays pending until completed.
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

Widget _wrap(Widget child, {bool reduced = false}) => MaterialApp(
  theme: AppTheme.light,
  builder: (context, c) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
    child: c!,
  ),
  home: Scaffold(body: child),
);

Widget _findPage(FacilityRepository repo) => MaterialApp(
  theme: AppTheme.light,
  home: FindHospitalPage(
    facilityRepository: repo,
    locationService: FakeLocationService(),
    tileProvider: StubTileProvider(),
  ),
);

Widget _callPage(FacilityRepository repo, {VoidCallback? onOpenDialer}) =>
    MaterialApp(
      theme: AppTheme.light,
      home: CallDoctorPage(
        facilityRepository: repo,
        locationService: FakeLocationService(),
        tileProvider: StubTileProvider(),
        onOpenDialer: onOpenDialer,
      ),
    );

void _phone(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pumpFor(WidgetTester tester, int ms) async {
  for (var i = 0; i < ms ~/ 50; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

double _progress(WidgetTester tester) {
  final b = tester.widget<AnimatedBuilder>(
    find.byKey(const Key('shimmer-sweep')),
  );
  return (b.listenable as Animation<double>).value;
}

void main() {
  setUpAll(loadBundledFonts);

  for (final width in [393.0, 360.0]) {
    testWidgets('list skeleton height matches the loaded list at $width', (
      tester,
    ) async {
      _phone(tester, width);
      await tester.pumpWidget(
        _findPage(
          FakeFacilityRepository(
            facilities: _hospitals,
            latency: const Duration(milliseconds: 400),
          ),
        ),
      );
      await _pumpFor(tester, 250);
      final skeleton = find.byKey(const Key('facility-list-skeleton'));
      expect(skeleton, findsOneWidget);
      final before = tester.getSize(skeleton).height;
      await _pumpFor(tester, 800);
      expect(skeleton, findsNothing);
      // Header plus cards. The OSM disclaimer under the cards has no
      // skeleton shape (it grows the page below the cards, nothing moves).
      final after =
          tester.getBottomLeft(find.byType(HospitalCard).last).dy -
          tester.getTopLeft(find.byType(FacilityList)).dy;
      expect(
        (after - before).abs(),
        lessThanOrEqualTo(2),
        reason: 'skeleton $before vs loaded $after',
      );
    });

    testWidgets('doctors skeleton height matches the loaded card at $width', (
      tester,
    ) async {
      _phone(tester, width);
      await tester.pumpWidget(
        _callPage(
          FakeFacilityRepository(
            facilities: _doctors,
            latency: const Duration(milliseconds: 400),
          ),
        ),
      );
      await _pumpFor(tester, 250);
      final skeleton = find.byKey(const Key('facility-list-skeleton'));
      expect(skeleton, findsOneWidget);
      final before = tester.getSize(skeleton).height;
      await _pumpFor(tester, 800);
      expect(skeleton, findsNothing);
      final after = tester.getSize(find.byKey(const Key('doctors-card'))).height;
      expect(
        (after - before).abs(),
        lessThanOrEqualTo(2),
        reason: 'skeleton $before vs loaded $after',
      );
    });
  }

  testWidgets('the dialer is tappable while the doctors load', (tester) async {
    _phone(tester, 393);
    var taps = 0;
    await tester.pumpWidget(
      _callPage(
        FakeFacilityRepository(
          facilities: _doctors,
          latency: const Duration(milliseconds: 400),
        ),
        onOpenDialer: () => taps++,
      ),
    );
    await _pumpFor(tester, 250);
    expect(find.byKey(const Key('facility-list-skeleton')), findsOneWidget);
    await tester.tap(find.byKey(const Key('dialer-button')));
    await tester.pump();
    expect(taps, 1);
    await _pumpFor(tester, 800);
  });

  testWidgets('Call a Doctor retry keeps the error card, no skeleton', (
    tester,
  ) async {
    _phone(tester, 393);
    final repo = _RetryRepo();
    await tester.pumpWidget(_callPage(repo));
    await _pumpFor(tester, 250);
    expect(find.byKey(const Key('facility-error-card')), findsOneWidget);
    expect(find.byType(Shimmer), findsNothing);
    await tester.ensureVisible(find.text('Retry'));
    await tester.pump();
    await tester.tap(find.text('Retry'));
    await _pumpFor(tester, 150);
    expect(repo.calls, 2);
    expect(find.byKey(const Key('facility-error-card')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(Shimmer), findsNothing);
    expect(find.byType(DoctorRowSkeleton), findsNothing);
    repo.pending.single.complete(_doctors);
    await _pumpFor(tester, 150);
    expect(find.byKey(const Key('doctors-card')), findsOneWidget);
  });

  testWidgets('Find a Hospital retry shows no skeleton', (tester) async {
    _phone(tester, 393);
    final repo = _RetryRepo();
    await tester.pumpWidget(_findPage(repo));
    await _pumpFor(tester, 250);
    expect(find.byKey(const Key('facility-error-card')), findsOneWidget);
    await tester.ensureVisible(find.text('Retry'));
    await tester.pump();
    await tester.tap(find.text('Retry'));
    await _pumpFor(tester, 150);
    expect(find.byKey(const Key('facility-error-card')), findsOneWidget);
    expect(find.byType(FacilityCardSkeleton), findsNothing);
    expect(find.byType(Shimmer), findsNothing);
    repo.pending.single.complete(_hospitals);
    await _pumpFor(tester, 150);
  });

  testWidgets('reduced motion off at runtime starts the sweep', (tester) async {
    const shimmer = Shimmer(child: SkeletonBox(height: 40));
    await tester.pumpWidget(_wrap(shimmer, reduced: true));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(_wrap(shimmer));
    expect(tester.hasRunningAnimations, isTrue);
    final a = _progress(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(_progress(tester), isNot(a));
    await tester.pumpWidget(_wrap(shimmer, reduced: true));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpAndSettle();
  });

  testWidgets('each skeleton exposes exactly one label, children hidden', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    _phone(tester, 393);
    for (final (child, label) in [
      (const FacilityListSkeleton(), 'Loading nearby facilities'),
      (const FindHospitalSkeleton(), 'Loading nearby facilities'),
      (const DoctorsCardSkeleton(), 'Loading nearby doctors'),
    ]) {
      await tester.pumpWidget(
        _wrap(SingleChildScrollView(child: child), reduced: true),
      );
      final texts = tester
          .widgetList<Semantics>(find.byType(Semantics))
          .where((s) => s.properties.label?.isNotEmpty ?? false)
          .map((s) => s.properties.label)
          .toList();
      expect(texts, [label]);
      expect(find.bySemanticsLabel(label), findsOneWidget);
      // The invisible measuring text of SkeletonText must not be read.
      expect(find.bySemanticsLabel('M'), findsNothing);
    }
    handle.dispose();
  });

  testWidgets('leaving the page mid-load disposes the tickers', (tester) async {
    _phone(tester, 393);
    await tester.pumpWidget(
      _callPage(
        FakeFacilityRepository(
          facilities: _doctors,
          latency: const Duration(milliseconds: 400),
        ),
      ),
    );
    await _pumpFor(tester, 150);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(const SizedBox());
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 1));
  });
}

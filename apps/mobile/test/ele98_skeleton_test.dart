// ELE-98: shimmer skeletons shaped like the loaded facility pages.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/presentation/call_doctor_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/facility_list.dart';
import 'package:zmen_mobile/features/doctor/presentation/facility_skeletons.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/location_gate.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/stub_tile_provider.dart';

const _hospital = Facility(
  id: 'node/1',
  name: 'Alpha General Hospital',
  type: FacilityType.hospital,
  specialties: {Specialty.general},
  lat: 14.5896,
  lon: 120.9611,
  distanceKm: 0,
  phone: '+63 2 8000 0001',
);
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

// A short name, so the row stays one line at 360 dp (a skeleton can't know how
// long a name will wrap).
const _shortDoctor = Facility(
  id: 'node/12',
  name: 'Dr. Reyes',
  type: FacilityType.doctor,
  specialties: {Specialty.general},
  lat: 14.6000,
  lon: 120.9850,
  distanceKm: 0,
  phone: '+63 2 8000 0012',
);

final _sweep = find.byKey(const Key('shimmer-sweep'));
final _mask = find.descendant(of: _sweep, matching: find.byType(ShaderMask));

Widget _app(Widget child, {bool reduced = false, double textScale = 1.0}) =>
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduced,
          textScaler: TextScaler.linear(textScale),
        ),
        child: c!,
      ),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

double _progress(WidgetTester tester) {
  final builder = tester.widget<AnimatedBuilder>(_sweep);
  return (builder.listenable as Animation<double>).value;
}

Future<void> _phone(WidgetTester tester, {double width = 393}) async {
  tester.view.physicalSize = Size(width, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  // Real fonts: the default test font is wider and wraps names, which would
  // make the height comparison meaningless.
  setUpAll(loadBundledFonts);

  group('Shimmer', () {
    testWidgets('sweeps: the animation value moves between pumps', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const Shimmer(child: SkeletonBox(height: 40))),
      );
      final first = _progress(tester);
      await tester.pump(const Duration(milliseconds: 400));
      final second = _progress(tester);
      expect(second, isNot(first));
      expect(tester.hasRunningAnimations, isTrue);
      expect(_mask, findsOneWidget);
    });

    testWidgets('with disableAnimations it is static: no sweep, no ticker', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const Shimmer(child: SkeletonBox(height: 40)), reduced: true),
      );
      expect(_sweep, findsNothing);
      expect(find.byType(ShaderMask), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.byType(SkeletonBox), findsOneWidget);
      // pumpAndSettle would time out if anything kept animating.
      await tester.pumpAndSettle();
    });

    testWidgets('stops its ticker when removed', (tester) async {
      await tester.pumpWidget(
        _app(const Shimmer(child: SkeletonBox(height: 40))),
      );
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpWidget(_app(const SizedBox()));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('reduced motion flipping on at runtime stops the sweep', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const Shimmer(child: SkeletonBox(height: 40))),
      );
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpWidget(
        _app(const Shimmer(child: SkeletonBox(height: 40)), reduced: true),
      );
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('exposes exactly one semantics label', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          const Shimmer(
            semanticsLabel: 'Loading nearby facilities',
            child: Column(
              children: [
                SkeletonBox(height: 40),
                SkeletonLine(width: 80),
                SkeletonCircle(size: 40),
                SkeletonText(style: AppTypography.caption, width: 60),
              ],
            ),
          ),
        ),
      );
      expect(
        find.bySemanticsLabel('Loading nearby facilities'),
        findsOneWidget,
      );
      final labelled = tester
          .widgetList<Semantics>(
            find.descendant(
              of: find.byType(Shimmer),
              matching: find.byType(Semantics),
            ),
          )
          .where((s) => s.properties.label?.isNotEmpty ?? false);
      expect(labelled, hasLength(1));
      handle.dispose();
    });
  });

  group('skeleton shapes', () {
    for (final width in [393.0, 360.0]) {
      testWidgets(
        'FacilityCardSkeleton is as tall as a HospitalCard at $width',
        (tester) async {
          await _phone(tester, width: width);
          await tester.pumpWidget(
            _app(
              const Column(
                children: [
                  HospitalCard(
                    key: Key('real'),
                    name: 'Alpha General Hospital',
                    distanceLabel: '1.2 km',
                    categoryLabel: 'Hospital',
                    typeIcon: Icons.local_hospital_outlined,
                    phone: '+63 2 8000 0001',
                  ),
                  Shimmer(child: FacilityCardSkeleton(key: Key('skeleton'))),
                ],
              ),
              reduced: true,
            ),
          );
          final real = tester.getSize(find.byKey(const Key('real'))).height;
          final skeleton = tester
              .getSize(find.byKey(const Key('skeleton')))
              .height;
          expect((skeleton - real).abs(), lessThanOrEqualTo(2));
        },
      );

      testWidgets('DoctorRowSkeleton is as tall as a doctor row at $width', (
        tester,
      ) async {
        await _phone(tester, width: width);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: CallDoctorPage(
              facilityRepository: FakeFacilityRepository(
                facilities: [_shortDoctor],
              ),
              locationService: FakeLocationService(),
            ),
          ),
        );
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        final real = tester
            .getSize(find.byKey(const Key('doctor-row-node/12')))
            .height;
        await tester.pumpWidget(
          _app(
            const Shimmer(child: DoctorRowSkeleton(key: Key('skeleton'))),
            reduced: true,
          ),
        );
        final skeleton = tester
            .getSize(find.byKey(const Key('skeleton')))
            .height;
        expect((skeleton - real).abs(), lessThanOrEqualTo(2));
      });
    }

    testWidgets('MapCardSkeleton is the map card height', (tester) async {
      await tester.pumpWidget(
        _app(const Shimmer(child: MapCardSkeleton(key: Key('map')))),
      );
      expect(
        tester.getSize(find.byKey(const Key('map'))).height,
        kLocationCardHeight,
      );
    });

    for (final (name, child) in [
      ('list', const FacilityListSkeleton()),
      ('doctors', const DoctorsCardSkeleton()),
      ('find hospital first check', const FindHospitalSkeleton()),
    ]) {
      testWidgets('$name skeleton does not overflow at 2.0x on 360 dp', (
        tester,
      ) async {
        await _phone(tester, width: 360);
        await tester.pumpWidget(_app(child, textScale: 2.0));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Find a Hospital', () {
    Widget page({Duration latency = const Duration(milliseconds: 500)}) =>
        MaterialApp(
          theme: AppTheme.light,
          home: FindHospitalPage(
            facilityRepository: FakeFacilityRepository(
              facilities: [_hospital],
              latency: latency,
            ),
            locationService: FakeLocationService(),
            tileProvider: StubTileProvider(),
          ),
        );

    testWidgets('first check shows the map shape and 3 card shapes', (
      tester,
    ) async {
      await _phone(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(page());
      expect(find.byKey(const Key('location-gate-loading')), findsOneWidget);
      expect(find.byType(MapCardSkeleton), findsOneWidget);
      expect(find.byType(FacilityCardSkeleton), findsNWidgets(3));
      expect(
        find.bySemanticsLabel('Loading nearby facilities'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('list load shows 3 card shapes, one label, then the list', (
      tester,
    ) async {
      await _phone(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(page());
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byKey(const Key('facility-list-skeleton')), findsOneWidget);
      expect(find.byType(FacilityCardSkeleton), findsNWidgets(3));
      expect(
        find.bySemanticsLabel('Loading nearby facilities'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(FacilityCardSkeleton), findsNothing);
      expect(find.text('Alpha General Hospital'), findsOneWidget);
      handle.dispose();
    });
  });

  group('Call a Doctor', () {
    Widget page() => MaterialApp(
      theme: AppTheme.light,
      home: CallDoctorPage(
        facilityRepository: FakeFacilityRepository(
          facilities: [_doctor],
          latency: const Duration(milliseconds: 500),
        ),
        locationService: FakeLocationService(),
      ),
    );

    testWidgets('first check and list load show doctor shapes, then rows', (
      tester,
    ) async {
      await _phone(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(page());
      expect(find.byKey(const Key('location-gate-loading')), findsOneWidget);
      expect(find.byType(DoctorRowSkeleton), findsWidgets);
      expect(find.bySemanticsLabel('Loading nearby doctors'), findsOneWidget);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byKey(const Key('facility-list-skeleton')), findsOneWidget);
      expect(find.byType(DoctorRowSkeleton), findsWidgets);
      expect(find.bySemanticsLabel('Loading nearby doctors'), findsOneWidget);
      expect(find.text('Open phone dialer'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(DoctorRowSkeleton), findsNothing);
      expect(find.text('Alpha Family Doctor'), findsOneWidget);
      handle.dispose();
    });
  });

  testWidgets('list skeleton header wraps like the loaded header at 360', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        const SingleChildScrollView(
          child: Column(
            children: [
              FacilityListHeader(count: 3, key: Key('real-header')),
              FacilityListSkeleton(),
            ],
          ),
        ),
        reduced: true,
      ),
    );
    final real = tester.getSize(find.byKey(const Key('real-header'))).height;
    final skeleton = find.byKey(const Key('facility-list-skeleton'));
    final cards = tester
        .getSize(find.byType(FacilityCardSkeleton).first)
        .height;
    // header + md gap + 3 cards + 2 card gaps
    final expected = real + AppSpacing.md + 3 * cards + 2 * AppSpacing.cardGap;
    expect(
      (tester.getSize(skeleton).height - expected).abs(),
      lessThanOrEqualTo(2),
    );
  });
}

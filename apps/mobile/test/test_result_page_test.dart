import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/pill_button.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/models/risk_level.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_relevance.dart';
import 'package:zmen_mobile/features/doctor/domain/location_service.dart';
import 'package:zmen_mobile/features/doctor/presentation/call_doctor_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'package:zmen_mobile/features/test/domain/test_flow_state.dart';
import 'package:zmen_mobile/features/test/presentation/test_result_page.dart';

const _clinic = Facility(
  id: 'node/9',
  name: 'Nearest Test Clinic',
  type: FacilityType.clinic,
  specialties: {Specialty.urology},
  lat: 14.6,
  lon: 120.98,
  distanceKm: 1.2,
  phone: '+63 2 8000 0009',
);

/// Never returns a facility the screening would not point to.
const _fertilityOnly = Facility(
  id: 'node/10',
  name: 'Fertility Only Center',
  type: FacilityType.clinic,
  specialties: {Specialty.fertility},
  lat: 14.6,
  lon: 120.98,
  distanceKm: 0.5,
);

class _ThrowingRepo implements FacilityRepository {
  @override
  Future<List<Facility>> findNearby(FacilityQuery query) async =>
      throw const FacilityException(FacilityErrorKind.network, 'test');
}

/// Counts every call so a test can prove nothing prompted for permission.
class _CountingLocation extends FakeLocationService {
  _CountingLocation({super.status});
  int statusCalls = 0;

  @override
  Future<LocationStatus> status() {
    statusCalls++;
    return super.status();
  }
}

Widget _page({
  double? ph = 7.4,
  double? concentration = 42,
  double? viscosity = 45,
  String result = 'Normal',
  String? saveError,
  DateTime? date,
  LocationService? location,
  FacilityRepository? repo,
  bool reduceMotion = false,
}) => MaterialApp(
  theme: AppTheme.light,
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(393, 852),
      disableAnimations: reduceMotion,
    ),
    child: TestResultPage(
      flowState: TestFlowState(
        phLevel: ph,
        spermConcentration: concentration,
        viscosity: viscosity,
      ),
      classificationResult: result,
      saveError: saveError,
      date: date ?? DateTime(2024, 10, 1, 9, 14),
      locationService: location ?? FakeLocationService(),
      facilityRepository:
          repo ?? FakeFacilityRepository(facilities: const [_clinic]),
    ),
  ),
);

Future<void> _load(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(page);
  await tester.pumpAndSettle();
}

Finder _card(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(AppCard));

Finder _pillIn(Finder card, String label) =>
    find.descendant(of: card, matching: find.text(label));

const _nearestKey = Key('nearest-clinic-card');
const _disclaimer = 'Screening support only, not a diagnosis';

void main() {
  group('verdict', () {
    testWidgets('Normal shows its title, pill and no BPH wording', (
      tester,
    ) async {
      await _load(tester, _page());
      expect(find.text('Normal Screening Result'), findsOneWidget);
      expect(find.text('BPH Flagged'), findsNothing);
      expect(find.text('Reports'), findsOneWidget);
    });

    testWidgets('BPH shows the flagged pill and title', (tester) async {
      await _load(tester, _page(ph: 6.8, concentration: 12, result: 'BPH'));
      expect(find.text('BPH Flagged'), findsWidgets);
      expect(find.text('Normal Screening Result'), findsNothing);
    });

    testWidgets('Unknown says the result could not be classified', (
      tester,
    ) async {
      await _load(tester, _page(result: 'garbage'));
      expect(find.text('Result could not be classified'), findsOneWidget);
      expect(find.text('Unknown'), findsOneWidget);
      expect(find.text('Normal Screening Result'), findsNothing);
    });

    testWidgets('none of the removed claims appear', (tester) async {
      for (final result in ['Normal', 'BPH', 'other']) {
        await _load(tester, _page(result: result));
        for (final text in [
          'Protocol Integrity',
          'Verified Benchmark',
          'Triplicate',
          'In-Network',
          'reviews',
          'Standard Liquefaction',
          'Possible Diagnosis',
        ]) {
          expect(find.textContaining(text), findsNothing, reason: text);
        }
      }
    });

    testWidgets('the date is the one passed in, with time', (tester) async {
      await _load(tester, _page(date: DateTime(2024, 10, 1, 9, 14)));
      expect(find.textContaining('Tuesday, Oct 1, 2024'), findsOneWidget);
      expect(find.textContaining('9:14 AM'), findsOneWidget);
    });

    testWidgets('the date handles PM and noon', (tester) async {
      await _load(tester, _page(date: DateTime(2025, 1, 5, 12, 5)));
      expect(find.textContaining('Sunday, Jan 5, 2025'), findsOneWidget);
      expect(find.textContaining('12:05 PM'), findsOneWidget);
    });
  });

  group('biomarkers', () {
    testWidgets('pH card: reference, value, unit, Normal pill, one tick', (
      tester,
    ) async {
      await _load(tester, _page(ph: 7.4));
      final card = _card('pH Level');
      expect(card, findsOneWidget);
      expect(_pillIn(card, 'Reference: >= 7.2'), findsOneWidget);
      expect(_pillIn(card, '7.4'), findsWidgets);
      expect(_pillIn(card, 'pH Units'), findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.byType(StatusPill)),
        findsOneWidget,
      );
      expect(_pillIn(card, 'Normal'), findsOneWidget);
      final bar = tester.widget<RangeBar>(
        find.descendant(of: card, matching: find.byType(RangeBar)),
      );
      // D1: only a lower bound, so the band runs from 7.2 to the scale end.
      expect(bar.referenceStart, 7.2);
      expect(bar.referenceEnd, isNull);
      expect(bar.threshold, isNull);
      expect(bar.caretMarker, isTrue);
    });

    testWidgets('the disclaimer note icon is primary', (tester) async {
      await _load(tester, _page());
      final icon = tester.widget<Icon>(
        find.byIcon(Icons.shield_outlined, skipOffstage: false),
      );
      expect(icon.color, AppColors.primary);
    });

    testWidgets('pH below 7.2 is flagged, not Normal', (tester) async {
      await _load(tester, _page(ph: 6.8, result: 'BPH'));
      final card = _card('pH Level');
      expect(_pillIn(card, 'Normal'), findsNothing);
      expect(_pillIn(card, 'Low'), findsOneWidget);
    });

    testWidgets('concentration card: lower limit 16, value, threshold', (
      tester,
    ) async {
      await _load(tester, _page(concentration: 42));
      final card = _card('Sperm Concentration');
      expect(_pillIn(card, 'Lower limit: >= 16 M/mL'), findsOneWidget);
      expect(_pillIn(card, '42'), findsOneWidget);
      expect(_pillIn(card, 'Million / mL'), findsOneWidget);
      expect(_pillIn(card, 'Threshold: 16 M/mL'), findsOneWidget);
      expect(_pillIn(card, 'Normal'), findsOneWidget);
      final bar = tester.widget<RangeBar>(
        find.descendant(of: card, matching: find.byType(RangeBar)),
      );
      expect(bar.threshold, 16);
    });

    testWidgets('pH of exactly 7.2 is Normal, 7.1 is Low', (tester) async {
      await _load(tester, _page(ph: 7.2));
      expect(_pillIn(_card('pH Level'), 'Normal'), findsOneWidget);
      expect(_pillIn(_card('pH Level'), 'Low'), findsNothing);

      await _load(tester, _page(ph: 7.1));
      expect(_pillIn(_card('pH Level'), 'Normal'), findsNothing);
      expect(_pillIn(_card('pH Level'), 'Low'), findsOneWidget);
    });

    testWidgets('concentration of exactly 16 is Normal', (tester) async {
      await _load(tester, _page(concentration: 16));
      final card = _card('Sperm Concentration');
      expect(_pillIn(card, 'Normal'), findsOneWidget);
      expect(_pillIn(card, 'Low'), findsNothing);
    });

    testWidgets('concentration of 15 is below the 16 limit', (tester) async {
      await _load(tester, _page(concentration: 15));
      expect(_pillIn(_card('Sperm Concentration'), 'Normal'), findsNothing);
      expect(_pillIn(_card('Sperm Concentration'), 'Low'), findsOneWidget);
    });

    testWidgets('viscosity shows the stored value and no status pill', (
      tester,
    ) async {
      await _load(tester, _page(viscosity: 45));
      final card = _card('Viscosity Assessment');
      expect(_pillIn(card, '45 / 100'), findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.byType(StatusPill)),
        findsNothing,
      );
      expect(find.textContaining(' cm'), findsNothing);
    });

    testWidgets('a skipped viscosity says Not recorded', (tester) async {
      await _load(tester, _page(viscosity: null));
      expect(
        _pillIn(_card('Viscosity Assessment'), 'Not recorded'),
        findsOneWidget,
      );
    });

    testWidgets('missing pH and concentration are not shown as 0 or Normal', (
      tester,
    ) async {
      await _load(tester, _page(ph: null, concentration: null));
      for (final title in ['pH Level', 'Sperm Concentration']) {
        final card = _card(title);
        expect(_pillIn(card, 'Not recorded'), findsOneWidget, reason: title);
        expect(
          find.descendant(of: card, matching: find.byType(StatusPill)),
          findsNothing,
          reason: title,
        );
        expect(
          find.descendant(of: card, matching: find.byType(RangeBar)),
          findsNothing,
          reason: title,
        );
      }
      expect(find.text('0'), findsNothing);
      expect(find.text('0.0'), findsNothing);
    });

    testWidgets('section header names the WHO 2021 standard', (tester) async {
      await _load(tester, _page());
      expect(find.text('Biomarker Breakdown'), findsOneWidget);
      expect(find.text('WHO 2021 Clinical Reference Standard'), findsOneWidget);
    });
  });

  group('disclaimer', () {
    for (final (name, result) in const [
      ('Normal', 'Normal'),
      ('BPH', 'BPH'),
      ('Unknown', 'x'),
    ]) {
      testWidgets('is shown for the $name verdict', (tester) async {
        await _load(tester, _page(result: result));
        await tester.scrollUntilVisible(
          find.textContaining(_disclaimer),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.textContaining(_disclaimer), findsOneWidget);
      });
    }

    testWidgets('is shown when the nearest section is hidden', (tester) async {
      await _load(
        tester,
        _page(location: FakeLocationService(status: LocationStatus.denied)),
      );
      expect(
        find.textContaining(_disclaimer, skipOffstage: false),
        findsOneWidget,
      );
    });

    testWidgets('is shown with a save error', (tester) async {
      await _load(tester, _page(saveError: 'Could not save'));
      expect(find.text('Could not save', skipOffstage: false), findsOneWidget);
      expect(
        find.textContaining(_disclaimer, skipOffstage: false),
        findsOneWidget,
      );
    });
  });

  group('Recommended Actions', () {
    testWidgets('the nearest clinic card shows with no rating or photo', (
      tester,
    ) async {
      await _load(tester, _page());
      await tester.scrollUntilVisible(
        find.text('Nearest Test Clinic'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Recommended Actions'), findsOneWidget);
      // One compact card: header row (label, km pill) and the facility row.
      final card = find.byKey(_nearestKey);
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('Nearest Clinic')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.textContaining(' km')),
        findsOneWidget,
      );
      expect(find.text('Call'), findsNothing);
      expect(find.text('Directions'), findsNothing);
      expect(find.text('Nearest Clinic'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(Icons.star), findsNothing);
    });

    testWidgets('Find Nearby is a white filled pill without an outline', (
      tester,
    ) async {
      await _load(tester, _page());
      await tester.scrollUntilVisible(
        find.text('Find Nearby Urologists & Clinics'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final pill = tester.widget<PillButton>(
        find.ancestor(
          of: find.text('Find Nearby Urologists & Clinics'),
          matching: find.byType(PillButton),
        ),
      );
      expect(pill.outline, isNull);
      expect(pill.background, AppColors.surfaceContainerLowest);
      expect(pill.foreground, AppColors.primary);
    });

    testWidgets('tapping the nearest card opens FindHospitalPage with this '
        'result', (tester) async {
      await _load(tester, _page(ph: 6.8, concentration: 12, result: 'BPH'));
      await tester.scrollUntilVisible(
        find.byKey(_nearestKey),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(_nearestKey));
      await tester.pumpAndSettle();
      final ctx = tester
          .widget<FindHospitalPage>(find.byType(FindHospitalPage))
          .screeningContext;
      expect(ctx, isNotNull);
      expect(ctx!.risk, RiskLevel.high);
      expect(ctx.phAbnormal, isTrue);
      expect(ctx.concentrationAbnormal, isTrue);
      // A high-risk result starts on the Urology chip.
      expect(defaultFilterFor(ctx), FacilityFilter.urology);
    });

    testWidgets('the button opens FindHospitalPage with this result', (
      tester,
    ) async {
      await _load(tester, _page(ph: 6.8, concentration: 12, result: 'BPH'));
      await tester.scrollUntilVisible(
        find.text('Find Nearby Urologists & Clinics'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Find Nearby Urologists & Clinics'));
      await tester.pumpAndSettle();
      final find_ = tester.widget<FindHospitalPage>(
        find.byType(FindHospitalPage),
      );
      final ctx = find_.screeningContext!;
      expect(ctx.risk, RiskLevel.high);
      expect(ctx.phAbnormal, isTrue);
      expect(ctx.concentrationAbnormal, isTrue);
    });

    testWidgets('a normal result passes normal flags', (tester) async {
      await _load(tester, _page());
      await tester.scrollUntilVisible(
        find.text('Find Nearby Urologists & Clinics'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Find Nearby Urologists & Clinics'));
      await tester.pumpAndSettle();
      final ctx = tester
          .widget<FindHospitalPage>(find.byType(FindHospitalPage))
          .screeningContext!;
      expect(ctx.risk, RiskLevel.low);
      expect(ctx.phAbnormal, isFalse);
      expect(ctx.concentrationAbnormal, isFalse);
    });

    for (final status in [
      LocationStatus.denied,
      LocationStatus.deniedForever,
      LocationStatus.servicesOff,
    ]) {
      testWidgets('no nearest card when location is ${status.name}', (
        tester,
      ) async {
        await _load(
          tester,
          _page(location: FakeLocationService(status: status)),
        );
        expect(find.byKey(_nearestKey), findsNothing);
        expect(find.text('Nearest Clinic'), findsNothing);
        expect(find.text('Nearest Test Clinic'), findsNothing);
        // The way to the full map stays.
        expect(
          find.text('Find Nearby Urologists & Clinics', skipOffstage: false),
          findsOneWidget,
        );
      });
    }

    testWidgets('never asks for location permission', (tester) async {
      final location = _CountingLocation(status: LocationStatus.denied);
      await _load(tester, _page(location: location));
      expect(location.requestCount, 0);
      expect(location.statusCalls, greaterThan(0));
      expect(location.openAppSettingsCount, 0);
      expect(location.openLocationSettingsCount, 0);
    });

    testWidgets('no permission request when location is granted either', (
      tester,
    ) async {
      final location = _CountingLocation();
      await _load(tester, _page(location: location));
      expect(location.requestCount, 0);
    });

    testWidgets('no nearest card when nothing is found', (tester) async {
      await _load(tester, _page(repo: FakeFacilityRepository.empty()));
      expect(find.byKey(_nearestKey), findsNothing);
    });

    testWidgets('no nearest card when the lookup fails, and no error text', (
      tester,
    ) async {
      await _load(tester, _page(repo: _ThrowingRepo()));
      expect(find.byKey(_nearestKey), findsNothing);
      expect(find.textContaining('error', skipOffstage: false), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('only a relevant facility is offered', (tester) async {
      // Normal result with abnormal concentration points to fertility.
      await _load(
        tester,
        _page(
          concentration: 10,
          repo: FakeFacilityRepository(
            facilities: const [_clinic, _fertilityOnly],
          ),
        ),
      );
      await tester.scrollUntilVisible(
        find.byKey(_nearestKey),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Fertility Only Center'), findsOneWidget);
      expect(find.text('Nearest Test Clinic'), findsNothing);
    });

    testWidgets('nothing happens after dispose while the lookup is slow', (
      tester,
    ) async {
      final repo = FakeFacilityRepository(
        facilities: const [_clinic],
        latency: const Duration(seconds: 1),
      );
      await tester.pumpWidget(_page(repo: repo));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    });
  });

  group('Call a Doctor carries the screening context (ELE-83)', () {
    // The fertility doctor is the nearer one, so only the context can put
    // the urologist first.
    const fertilityDoctor = Facility(
      id: 'node/21',
      name: 'Near Fertility Doctor',
      type: FacilityType.doctor,
      specialties: {Specialty.fertility},
      lat: 14.6000,
      lon: 120.9850,
      distanceKm: 0,
      phone: '+63 2 8000 0021',
    );
    const urologyDoctor = Facility(
      id: 'node/22',
      name: 'Far Urology Doctor',
      type: FacilityType.doctor,
      specialties: {Specialty.urology},
      lat: 14.6100,
      lon: 120.9900,
      distanceKm: 0,
      phone: '+63 2 8000 0022',
    );
    final repo = FakeFacilityRepository(
      facilities: const [fertilityDoctor, urologyDoctor],
    );

    Future<void> openCallADoctor(WidgetTester tester, Widget page) async {
      await _load(tester, page);
      await tester.scrollUntilVisible(
        find.text('Call a Doctor'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Call a Doctor'));
      await tester.pumpAndSettle();
    }

    double rowTop(WidgetTester tester, String id) =>
        tester.getTopLeft(find.byKey(Key('doctor-row-$id'))).dy;

    String selectedChip(WidgetTester tester) => tester
        .widgetList<AppChip>(find.byType(AppChip))
        .singleWhere((c) => c.selected == true)
        .label;

    testWidgets('a BPH result passes its context to the page', (tester) async {
      await openCallADoctor(
        tester,
        _page(ph: 6.8, concentration: 12, result: 'BPH', repo: repo),
      );
      final ctx = tester
          .widget<CallDoctorPage>(find.byType(CallDoctorPage))
          .screeningContext;
      expect(ctx, isNotNull);
      expect(ctx!.risk, RiskLevel.high);
      expect(ctx.phAbnormal, isTrue);
      expect(ctx.concentrationAbnormal, isTrue);
    });

    testWidgets('a BPH result lists the urologist before a nearer fertility '
        'doctor', (tester) async {
      await openCallADoctor(
        tester,
        _page(ph: 6.8, concentration: 12, result: 'BPH', repo: repo),
      );
      expect(rowTop(tester, 'node/22'), lessThan(rowTop(tester, 'node/21')));
    });

    testWidgets('a BPH result opens the hospital list on Urology', (
      tester,
    ) async {
      await openCallADoctor(
        tester,
        _page(ph: 6.8, concentration: 12, result: 'BPH', repo: repo),
      );
      await tester.tap(find.byKey(const Key('hospital-row')));
      await tester.pumpAndSettle();
      expect(find.byType(FindHospitalPage), findsOneWidget);
      expect(selectedChip(tester), 'Urology');
      expect(find.byIcon(Icons.check), findsOneWidget);
    });

    testWidgets('a low-risk result with low concentration lists the fertility '
        'doctor first and opens the list on Fertility', (tester) async {
      // Urology doctor made nearer here, so only the context can reorder.
      final flipped = FakeFacilityRepository(
        facilities: const [
          Facility(
            id: 'node/22',
            name: 'Near Urology Doctor',
            type: FacilityType.doctor,
            specialties: {Specialty.urology},
            lat: 14.6000,
            lon: 120.9850,
            distanceKm: 0,
            phone: '+63 2 8000 0022',
          ),
          Facility(
            id: 'node/21',
            name: 'Far Fertility Doctor',
            type: FacilityType.doctor,
            specialties: {Specialty.fertility},
            lat: 14.6100,
            lon: 120.9900,
            distanceKm: 0,
            phone: '+63 2 8000 0021',
          ),
        ],
      );
      await openCallADoctor(
        tester,
        _page(ph: 7.4, concentration: 12, result: 'Normal', repo: flipped),
      );
      expect(rowTop(tester, 'node/21'), lessThan(rowTop(tester, 'node/22')));
      await tester.tap(find.byKey(const Key('hospital-row')));
      await tester.pumpAndSettle();
      expect(selectedChip(tester), 'Fertility');
    });
  });

  group('navigation and states', () {
    testWidgets('Call a Doctor and the close button are still there', (
      tester,
    ) async {
      await _load(tester, _page());
      expect(find.text('Call a Doctor', skipOffstage: false), findsOneWidget);
      expect(find.text('Back to Home', skipOffstage: false), findsOneWidget);
    });

    testWidgets('a reopened report offers Back to History', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: TestResultPage(
            flowState: TestFlowState(phLevel: 7.4, spermConcentration: 42),
            classificationResult: 'Normal',
            closeLabel: 'Back to History',
            locationService: FakeLocationService(),
            facilityRepository: FakeFacilityRepository.empty(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Back to History', skipOffstage: false), findsOneWidget);
    });

    testWidgets('the verdict is visible at once under reduced motion', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_page(reduceMotion: true));
      await tester.pump();
      expect(find.text('Normal Screening Result'), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text('Normal Screening Result'),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
    });

    testWidgets('the loading state of the nearest lookup shows nothing extra', (
      tester,
    ) async {
      final completer = Completer<List<Facility>>();
      await tester.pumpWidget(_page(repo: _PendingRepo(completer)));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byKey(_nearestKey), findsNothing);
      completer.complete(const [_clinic]);
      await tester.pumpAndSettle();
      expect(find.byKey(_nearestKey, skipOffstage: false), findsOneWidget);
    });
  });
}

class _PendingRepo implements FacilityRepository {
  _PendingRepo(this.completer);
  final Completer<List<Facility>> completer;

  @override
  Future<List<Facility>> findNearby(FacilityQuery query) => completer.future;
}

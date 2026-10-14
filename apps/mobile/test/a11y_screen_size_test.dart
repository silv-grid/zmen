import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/main_shell.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/hospital_details_sheet.dart';
import 'package:zmen_mobile/core/widgets/primary_button.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/data/repositories/auth_repository.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/auth/presentation/login_page.dart';
import 'package:zmen_mobile/features/auth/presentation/signup_page.dart';
import 'package:zmen_mobile/features/auth/presentation/verify_email_screen.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/location_service.dart';
import 'package:zmen_mobile/features/doctor/presentation/call_doctor_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'package:zmen_mobile/features/help/presentation/help_page.dart';
import 'package:zmen_mobile/features/history/presentation/history_detail_page.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/legal/presentation/privacy_terms_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';
import 'package:zmen_mobile/features/profile/presentation/edit_profile_page.dart';
import 'package:zmen_mobile/features/test/domain/test_flow_state.dart';
import 'package:zmen_mobile/features/test/presentation/finished_test_page.dart';
import 'package:zmen_mobile/features/test/presentation/ph_test_page.dart';
import 'package:zmen_mobile/features/test/presentation/semen_test_page.dart';
import 'package:zmen_mobile/features/test/presentation/start_test_page.dart';
import 'package:zmen_mobile/features/test/presentation/test_result_page.dart';
import 'package:zmen_mobile/features/test/presentation/viscosity_test_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/fake_app_services.dart';
import 'helpers/sdk_fonts.dart';
import 'helpers/stub_tile_provider.dart';

/// ELE-57: every screen at text scale 1.3 on two phone sizes. A screen fails
/// on any layout exception (RenderFlex overflow), on a button label or other
/// capped text that the larger text pushes into an ellipsis, and on a tap
/// target under 48 px or an unlabeled one.

const _sizes = <String, Size>{
  'small 360x640': Size(360, 640),
  'large 412x915': Size(412, 915),
};

class _FakeUser extends Fake implements User {
  @override
  String get uid => 'a11y-user';
  @override
  String? get displayName => 'Username';
  @override
  String? get email => 'username@example.com';
}

class _FakeAuth extends Fake implements FirebaseAuth {
  @override
  User? get currentUser => _FakeUser();
}

HistoryEntry _entry(DateTime at, {bool high = false}) => HistoryEntry(
  id: '${at.millisecondsSinceEpoch}',
  title: 'Assessment',
  result: high ? 'BPH' : 'Normal',
  resultBadge: high ? 'high' : 'low',
  sourceId: 'x',
  createdAt: at,
  phLevel: high ? 8.1 : 7.4,
  spermConcentration: high ? 12 : 42,
  viscosity: 40,
);

final _now = DateTime(2026, 10, 1, 9, 30);
final _entries = [
  _entry(DateTime(2026, 10, 1, 9, 14)),
  _entry(DateTime(2026, 9, 29, 20, 2), high: true),
  _entry(DateTime(2026, 9, 12, 10, 30)),
];

Stream<List<HistoryEntry>> _history() => Stream.value(_entries);
Future<HistoryEntry> _fill(HistoryEntry e) async => e;

/// A page as the app shows it: pushed, so the back arrow is present.
class _Pushed extends StatefulWidget {
  const _Pushed(this.page);

  final Widget page;

  @override
  State<_Pushed> createState() => _PushedState();
}

class _PushedState extends State<_Pushed> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => widget.page));
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

typedef _Case = ({String name, Widget Function() build, bool pushed});

_Case _c(String name, Widget Function() build, {bool pushed = true}) =>
    (name: name, build: build, pushed: pushed);

// Close to the fake location so every marker is inside the map card: a marker
// the card clips at its edge is a sliver, not a tap target.
const _nearby = <Facility>[
  Facility(
    id: 'node/1',
    name: 'Alpha Family Doctor',
    type: FacilityType.doctor,
    specialties: {Specialty.general},
    lat: 14.5997,
    lon: 120.9845,
    distanceKm: 0,
    phone: '+63 2 8000 0001',
  ),
  Facility(
    id: 'node/2',
    name: 'Beta Urology Clinic',
    type: FacilityType.clinic,
    specialties: {Specialty.urology},
    lat: 14.6001,
    lon: 120.9840,
    distanceKm: 0,
    phone: '+63 2 8000 0002',
  ),
  Facility(
    id: 'node/3',
    name: 'Gamma General Hospital',
    type: FacilityType.hospital,
    specialties: {Specialty.general},
    lat: 14.5993,
    lon: 120.9838,
    distanceKm: 0,
    phone: '+63 2 8000 0003',
  ),
];

Widget _doctors({
  LocationStatus status = LocationStatus.granted,
  FacilityRepository? repository,
}) => CallDoctorPage(
  facilityRepository: repository ?? FakeFacilityRepository(facilities: _nearby),
  locationService: FakeLocationService(status: status),
  tileProvider: StubTileProvider(),
  onOpenDialer: () {},
);

Widget _hospitals({LocationStatus status = LocationStatus.granted}) =>
    FindHospitalPage(
      facilityRepository: FakeFacilityRepository(facilities: _nearby),
      locationService: FakeLocationService(status: status),
      tileProvider: StubTileProvider(),
    );

final _cases = <_Case>[
  _c('login', () => const LoginPage(), pushed: false),
  _c('signup', () => const SignUpPage(), pushed: false),
  _c('verify email', () => const VerifyEmailScreen(), pushed: false),
  _c('main shell (home)', () => const MainShell(), pushed: false),
  _c(
    'home',
    () => HomePage(
      historyStream: _history,
      fillMetrics: _fill,
      userName: 'Marcus',
      clock: () => _now,
      onOpenCare: () {},
    ),
    pushed: false,
  ),
  _c(
    'home (empty)',
    () => HomePage(
      historyStream: () => Stream.value(const []),
      fillMetrics: _fill,
      userName: 'Marcus',
      clock: () => _now,
      onOpenCare: () {},
    ),
    pushed: false,
  ),
  _c(
    'history',
    () => HistoryPage(
      historyStream: _history,
      fillMetrics: _fill,
      clock: () => _now,
    ),
  ),
  _c(
    'history (empty)',
    () => HistoryPage(
      historyStream: () => Stream.value(const []),
      fillMetrics: _fill,
      clock: () => _now,
    ),
  ),
  _c('history detail', () => HistoryDetailPage(entry: _entries[1])),
  _c('start test', () => const StartTestPage()),
  _c('ph test', () => const PhTestPage()),
  _c('semen test', () => SemenTestPage(flowState: TestFlowState(phLevel: 7.2))),
  _c(
    'viscosity test',
    () => ViscosityTestPage(
      flowState: TestFlowState(phLevel: 7.2, spermConcentration: 61),
    ),
  ),
  _c(
    'finished test',
    () => FinishedTestPage(
      flowState: TestFlowState(
        phLevel: 7.2,
        spermConcentration: 61,
        viscosity: 45,
      ),
      classificationResult: 'Normal',
    ),
  ),
  _c(
    'result normal',
    () => TestResultPage(
      flowState: TestFlowState(
        phLevel: 7.2,
        spermConcentration: 61,
        viscosity: 45,
      ),
      classificationResult: 'Normal',
    ),
  ),
  _c(
    'result BPH',
    () => TestResultPage(
      flowState: TestFlowState(phLevel: 6.8, spermConcentration: 12),
      classificationResult: 'BPH',
    ),
  ),
  _c(
    'account settings',
    () => AccountSettingsPage(auth: AuthRepository(auth: _FakeAuth())),
  ),
  _c(
    'edit profile',
    () => EditProfilePage(
      loadProfile: () async => const EditProfileData(
        name: 'Marcus Vance',
        age: '35',
        address: '742 Evergreen Terrace, Springfield, OR 97477',
        email: 'marcus.vance@example.com',
      ),
    ),
  ),
  _c('privacy and terms', () => const PrivacyTermsPage()),
  _c('help', () => const HelpPage()),
  _c('call a doctor', _doctors),
  _c('call a doctor (denied)', () => _doctors(status: LocationStatus.denied)),
  _c(
    'call a doctor (denied forever)',
    () => _doctors(status: LocationStatus.deniedForever),
  ),
  _c(
    'call a doctor (services off)',
    () => _doctors(status: LocationStatus.servicesOff),
  ),
  _c(
    'call a doctor (empty)',
    () => _doctors(repository: FakeFacilityRepository.empty()),
  ),
  _c(
    'call a doctor (fetch error)',
    () => _doctors(
      repository: FakeFacilityRepository.failing(FacilityErrorKind.network),
    ),
  ),
  _c('find a hospital', _hospitals),
  _c(
    'find a hospital (denied)',
    () => _hospitals(status: LocationStatus.denied),
  ),
  _c(
    'find a hospital (denied forever)',
    () => _hospitals(status: LocationStatus.deniedForever),
  ),
  _c(
    'find a hospital (services off)',
    () => _hospitals(status: LocationStatus.servicesOff),
  ),
];

Future<void> _pumpCase(
  WidgetTester tester,
  _Case c,
  Size size, {
  double textScale = 1.3,
  bool systemBars = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  if (systemBars) {
    const bars = FakeViewPadding(top: _inset, bottom: _inset);
    tester.view.padding = bars;
    tester.view.viewPadding = bars;
  }
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearAllTestValues();
  });
  final page = c.build();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: c.pushed ? _Pushed(page) : page,
      debugShowCheckedModeBanner: false,
    ),
  );
  // Screens that start platform or network work never settle: fixed frames.
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// Paragraphs the layout cut off: an ellipsis from `maxLines`, or a box fixed
/// shorter than its text.
List<String> _truncated(WidgetTester tester) {
  final cut = <String>[];
  void visit(RenderObject node) {
    if (node is RenderParagraph) {
      final text = node.text.toPlainText();
      if (node.didExceedMaxLines) cut.add(text);
      // A box fixed shorter than its text hides the lines without an
      // exception or an ellipsis.
      if (node.getMaxIntrinsicHeight(node.size.width) > node.size.height + 1) {
        cut.add('$text (clipped by a fixed height)');
      }
    }
    node.visitChildren(visit);
  }

  visit(tester.binding.renderViews.first);
  return cut;
}

/// System bars: a 24 px status bar on top and a 24 px gesture bar below.
const _inset = 48.0;

/// Text whose box reaches into the system bar band at the edge it was
/// scrolled to. The bar, not the page, owns those pixels.
List<String> _underSystemBars(WidgetTester tester, {required bool bottom}) {
  final height = tester.view.physicalSize.height;
  final hit = <String>[];
  void visit(RenderObject node) {
    if (node is RenderParagraph && node.attached && node.hasSize) {
      final box = node.localToGlobal(Offset.zero) & node.size;
      final onScreen = box.bottom > 0 && box.top < height;
      final inBand = bottom
          ? box.bottom > height - _inset
          : box.top < _inset && box.bottom > 0;
      if (onScreen && inBand && node.size.height > 0) {
        hit.add(node.text.toPlainText());
      }
    }
    node.visitChildren(visit);
  }

  visit(tester.binding.renderViews.first);
  return hit;
}

void _scrollAllTo(WidgetTester tester, {required bool end}) {
  for (final state in tester.stateList<ScrollableState>(
    find.byType(Scrollable),
  )) {
    final position = state.position;
    position.jumpTo(end ? position.maxScrollExtent : position.minScrollExtent);
  }
}

void main() {
  setUpAll(() async {
    await loadBundledFonts();
    await loadSdkFonts();
  });

  for (final size in _sizes.entries) {
    group('text scale 1.3 at ${size.key}', () {
      for (final c in _cases) {
        testWidgets('${c.name}: no overflow, no truncated text', (
          tester,
        ) async {
          await _pumpCase(tester, c, size.value);
          expect(tester.takeException(), isNull);
          expect(_truncated(tester), isEmpty);
        });

        testWidgets('${c.name}: tap targets and labels', (tester) async {
          final handle = tester.ensureSemantics();
          await _pumpCase(tester, c, size.value);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          handle.dispose();
        });
      }
    });
  }
  for (final size in _sizes.entries) {
    group('safe areas at ${size.key}', () {
      for (final c in _cases.where((c) => c.pushed || c.name == 'home')) {
        testWidgets('${c.name}: nothing under the system bars', (tester) async {
          await _pumpCase(tester, c, size.value, systemBars: true);
          expect(_underSystemBars(tester, bottom: false), isEmpty);
          _scrollAllTo(tester, end: true);
          await tester.pump(const Duration(milliseconds: 250));
          expect(_underSystemBars(tester, bottom: true), isEmpty);
        });
      }
    });
  }
  group('map markers', () {
    Future<void> pumpMap(WidgetTester tester) async {
      await _pumpCase(
        tester,
        _c('find a hospital', _hospitals),
        const Size(393, 852),
        textScale: 1.0,
      );
    }

    final marker = find.byKey(const Key('facility-marker-node/1'));

    testWidgets('are 48x48 hit areas around a 36x36 pin on the coordinate', (
      tester,
    ) async {
      await pumpMap(tester);
      final area = tester.getRect(marker);
      expect(area.size, const Size(48, 48));
      final pin = tester.getRect(
        find.descendant(
          of: marker,
          matching: find.byKey(const ValueKey('map-marker-facility')),
        ),
      );
      expect(pin.size, const Size(36, 36));
      // The pin is centred in the box, so it sits where it always did.
      expect(pin.center, area.center);
    });

    testWidgets('announce the facility name as a button', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpMap(tester);
      expect(
        tester.getSemantics(marker),
        matchesSemantics(
          label: 'Alpha Family Doctor',
          isButton: true,
          hasTapAction: true,
          hasSelectedState: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('select when tapped at the edge of the 48 area', (
      tester,
    ) async {
      await pumpMap(tester);
      await tester.tapAt(tester.getRect(marker).topLeft + const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(find.byType(HospitalDetailsSheet), findsOneWidget);
    });
  });

  group('Call a Doctor permission panel', () {
    testWidgets('puts an outlined dialer under the primary grant button', (
      tester,
    ) async {
      await _pumpCase(
        tester,
        _c(
          'call a doctor (denied)',
          () => _doctors(status: LocationStatus.denied),
        ),
        const Size(393, 1000),
        textScale: 1.0,
      );
      final panel = find.byKey(const Key('location-permission-panel'));
      Finder inPanel(Finder f) => find.descendant(of: panel, matching: f);
      final primary = inPanel(find.byType(PrimaryButton));
      expect(primary, findsNWidgets(2));
      final grant = tester.getTopLeft(primary.first).dy;
      final dialer = find.byKey(const Key('dialer-button'));
      expect(inPanel(dialer), findsOneWidget);
      expect(grant, lessThan(tester.getTopLeft(dialer).dy));
      // Outlined: a white pill with a border, not the filled primary.
      final shape = tester
          .widget<FilledButton>(
            find.descendant(of: dialer, matching: find.byType(FilledButton)),
          )
          .style!
          .shape!
          .resolve({});
      expect((shape as StadiumBorder).side, isNot(BorderSide.none));
    });
  });
  group('browse mode and week strip', () {
    for (final size in _sizes.entries) {
      for (final scale in [1.0, 1.3]) {
        testWidgets('browse mode at ${size.key} @ $scale: 48 px target, no '
            'truncation', (tester) async {
          final handle = tester.ensureSemantics();
          await _pumpCase(
            tester,
            _c(
              'find a hospital (browse)',
              () => _hospitals(status: LocationStatus.denied),
            ),
            size.value,
            textScale: scale,
          );
          await tester.tap(find.text('Browse the map instead'));
          for (var i = 0; i < 3; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
          final pill = find.byKey(const Key('search-this-area'));
          expect(pill, findsOneWidget);
          expect(tester.takeException(), isNull);
          expect(tester.getSize(pill).height, greaterThanOrEqualTo(48));
          expect(_truncated(tester), isEmpty);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          handle.dispose();
        });
      }
    }

    testWidgets('TODAY stays on one line at 1.3 on 360x640', (tester) async {
      await _pumpCase(
        tester,
        _c('main shell (home)', () => const MainShell(), pushed: false),
        const Size(360, 640),
      );
      final label = find.text('TODAY');
      expect(label, findsOneWidget);
      final paragraph = tester.renderObject<RenderParagraph>(label);
      // One line of 10 px text at 1.3 is about 17 px tall, two lines 34.
      expect(paragraph.size.height, lessThan(24));
    });
  });
}

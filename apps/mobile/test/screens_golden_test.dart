@Tags(['golden'])
library;

import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/main_shell.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/features/auth/presentation/login_page.dart';
import 'package:zmen_mobile/features/auth/presentation/signup_page.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/presentation/call_doctor_page.dart';
import 'package:zmen_mobile/features/help/presentation/help_page.dart';
import 'package:zmen_mobile/features/legal/presentation/privacy_terms_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';
import 'package:zmen_mobile/data/repositories/auth_repository.dart';
import 'package:zmen_mobile/features/auth/presentation/verify_email_screen.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';
import 'package:zmen_mobile/features/profile/presentation/edit_profile_page.dart';
import 'package:zmen_mobile/features/test/presentation/ph_test_page.dart';
import 'package:zmen_mobile/features/test/presentation/semen_test_page.dart';
import 'package:zmen_mobile/features/test/domain/test_flow_state.dart';
import 'package:zmen_mobile/features/test/presentation/start_test_page.dart';
import 'package:zmen_mobile/features/test/presentation/test_result_page.dart';
import 'package:zmen_mobile/features/test/presentation/viscosity_test_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/sdk_fonts.dart';
import 'helpers/stub_tile_provider.dart';
import 'helpers/fake_app_services.dart';

/// Renders each screen to a PNG so the layout can be reviewed without a
/// device. Run with:
///
///     flutter test test/screens_golden_test.dart --update-goldens --run-skipped
///
/// These are review artifacts, not assertions about pixels — they are tagged
/// `golden` so a normal `flutter test` run skips them and they cannot fail CI
/// over a font-rendering difference. They double as the screenshots in the
/// README, which is why real fonts are loaded below.
///
/// `flutter test` ships no fonts, so text renders as filled boxes by default.
/// Roboto and the Material icon font are taken from the Flutter SDK's own
/// cache (see helpers/sdk_fonts.dart).
Future<void> _loadFonts() async {
  // The app's own fonts (PlusJakartaSans, Inter), straight from the asset
  // bundle so the harness and the pubspec cannot drift apart. First, so the
  // early return below for a missing SDK font cache cannot skip it.
  await loadBundledFonts();

  // Roboto and the Material icon font come from the Flutter SDK's own cache.
  // Throws if they are missing: silent box-glyph screenshots look like a
  // rendering bug rather than a missing font.
  await loadSdkFonts();

  // Roboto carries no emoji glyphs, and the design uses a few (the greeting
  // wave, the result verdict). Registering the OS emoji font into the same
  // family group lets the shaper fall back for those codepoints instead of
  // drawing tofu boxes in the screenshots.
  for (final (family, path) in const [
    ('Segoe UI Emoji', r'C:\Windows\Fonts\seguiemj.ttf'),
    ('Apple Color Emoji', '/System/Library/Fonts/Apple Color Emoji.ttc'),
    ('Noto Color Emoji', '/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf'),
  ]) {
    final f = File(path);
    if (!f.existsSync()) continue;
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
    await loader.load();
    break;
  }
}

HistoryEntry _historyEntry(
  DateTime? at,
  double? ph,
  double? concentration,
  double? viscosity, {
  bool high = false,
}) => HistoryEntry(
  id: '${at?.millisecondsSinceEpoch}',
  title: 'Assessment',
  result: high ? 'BPH' : 'Normal',
  resultBadge: high ? 'high' : 'low',
  sourceId: 'x',
  createdAt: at,
  phLevel: ph,
  spermConcentration: concentration,
  viscosity: viscosity,
);

Future<void> _shoot(
  WidgetTester tester,
  String name,
  Widget page, {
  Size size = const Size(393, 852), // the design's reference frame
  bool settle = true,
  Future<void> Function()? beforeShot,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  // flutter_test disables shadow blur, which draws every BoxShadow as a hard
  // band. Turn it on for the capture. The reset must happen inside the test
  // body: resetting in tearDown trips the "painting debug variable was
  // changed" invariant check.
  final shadowsWereDisabled = debugDisableShadows;
  debugDisableShadows = false;
  try {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: fakeServicesBuilder,
        home: page,
        debugShowCheckedModeBanner: false,
      ),
    );
    if (settle) {
      // Settle rather than pump a fixed slice: the report's verdict arrives on a
      // delayed curve, and a fixed pump captured it mid-fade — an empty gap in
      // the screenshot that looked like missing content.
      await tester.pumpAndSettle();
    } else {
      // Screens that kick off network or platform work on mount never settle in
      // a test, so they are pumped a fixed number of frames instead.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await beforeShot?.call();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  } finally {
    debugDisableShadows = shadowsWereDisabled;
  }
}

/// The page is always pushed in the real app, so its back arrow (hidden when
/// there is nothing to pop) only shows when it is pushed here too.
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

class _FakeUser extends Fake implements User {
  @override
  String get uid => 'golden-user';
  @override
  String? get displayName => 'Username';
  @override
  String? get email => 'username@example.com';
}

class _FakeAuth extends Fake implements FirebaseAuth {
  @override
  User? get currentUser => _FakeUser();
}

/// Fictional doctors near the fake location, for the Call a Doctor shot.
const _goldenDoctors = <Facility>[
  Facility(
    id: 'node/1',
    name: 'Sample Family Doctor',
    type: FacilityType.doctor,
    specialties: {Specialty.general},
    lat: 14.6010,
    lon: 120.9860,
    distanceKm: 0,
    phone: '+63 2 8000 0001',
  ),
  Facility(
    id: 'node/2',
    name: 'Sample Urology Doctor',
    type: FacilityType.doctor,
    specialties: {Specialty.urology},
    lat: 14.6100,
    lon: 120.9900,
    distanceKm: 0,
    phone: '+63 2 8000 0002',
  ),
  Facility(
    id: 'node/3',
    name: 'Sample Fertility Doctor',
    type: FacilityType.doctor,
    specialties: {Specialty.fertility},
    lat: 14.6200,
    lon: 120.9950,
    distanceKm: 0,
  ),
];

void main() {
  // Once for the suite, outside any test's fake-async zone.
  setUpAll(_loadFonts);

  testWidgets('login', (t) => _shoot(t, 'login', const LoginPage()));
  testWidgets('signup', (t) => _shoot(t, 'signup', const SignUpPage()));
  testWidgets('shell_home', (t) => _shoot(t, 'shell_home', const MainShell()));
  testWidgets(
    'start_test',
    (t) => _shoot(t, 'start_test', const _Pushed(StartTestPage())),
  );
  testWidgets(
    'viscosity',
    (t) => _shoot(
      t,
      'viscosity',
      ViscosityTestPage(
        flowState: TestFlowState(phLevel: 7.2, spermConcentration: 61),
      ),
    ),
  );
  testWidgets(
    'result_normal',
    (t) => _shoot(
      t,
      'result_normal',
      TestResultPage(
        flowState: TestFlowState(
          phLevel: 7.2,
          spermConcentration: 61,
          viscosity: 45,
        ),
        classificationResult: 'Normal',
      ),
    ),
  );
  testWidgets(
    'result_bph',
    (t) => _shoot(
      t,
      'result_bph',
      TestResultPage(
        flowState: TestFlowState(phLevel: 6.8, spermConcentration: 12),
        classificationResult: 'BPH',
      ),
    ),
  );
  testWidgets(
    'call_doctor',
    (t) => _shoot(
      t,
      'call_doctor',
      _Pushed(
        CallDoctorPage(
          facilityRepository: FakeFacilityRepository(
            facilities: _goldenDoctors,
          ),
          locationService: FakeLocationService(),
          tileProvider: StubTileProvider(),
        ),
      ),
      size: const Size(393, 1000),
    ),
  );
  testWidgets('help', (t) => _shoot(t, 'help', const HelpPage()));
  testWidgets(
    'account',
    (t) => _shoot(
      t,
      'account',
      _Pushed(AccountSettingsPage(auth: AuthRepository(auth: _FakeAuth()))),
    ),
  );
  testWidgets(
    'privacy_terms',
    (t) => _shoot(t, 'privacy_terms', const _Pushed(PrivacyTermsPage())),
  );
  // The page scrolls; a tall frame shows every section for review against the
  // full-length PNG.
  testWidgets(
    'privacy_terms_full',
    (t) => _shoot(
      t,
      'privacy_terms_full',
      const _Pushed(PrivacyTermsPage()),
      size: const Size(393, 2600),
    ),
  );
  testWidgets(
    'edit_profile',
    (t) => _shoot(
      t,
      'edit_profile',
      _Pushed(
        EditProfilePage(
          loadProfile: () async => const EditProfileData(
            name: 'Marcus Vance',
            age: '35',
            address: '742 Evergreen Terrace, Springfield, OR 97477',
            email: 'marcus.vance@example.com',
          ),
        ),
      ),
    ),
  );
  testWidgets(
    'history',
    (t) => _shoot(
      t,
      'history',
      _Pushed(
        HistoryPage(
          clock: () => DateTime(2026, 10, 1, 9, 30),
          historyStream: () => Stream.value([
            _historyEntry(DateTime(2026, 10, 1, 9, 14), 7.4, 42, null),
            _historyEntry(
              DateTime(2026, 9, 29, 20, 2),
              8.1,
              12,
              40,
              high: true,
            ),
            _historyEntry(DateTime(2026, 9, 12, 10, 30), 7.3, 28, 35),
            // Predates the stored metrics: filled through the fallback.
            _historyEntry(DateTime(2026, 8, 4, 14, 15), null, null, null),
          ]),
          fillMetrics: (e) async => _historyEntry(e.createdAt, 7.2, 22, null),
        ),
      ),
      size: const Size(393, 1900),
    ),
  );
  testWidgets(
    'verify_email',
    (t) => _shoot(t, 'verify_email', const VerifyEmailScreen()),
  );
  testWidgets(
    'ph_test',
    (t) => _shoot(t, 'ph_test', const PhTestPage(), settle: false),
  );
  testWidgets(
    'semen_test',
    (t) => _shoot(
      t,
      'semen_test',
      SemenTestPage(flowState: TestFlowState(phLevel: 7.2)),
      settle: false,
    ),
  );
  testWidgets('semen_test_denied', (t) async {
    // Camera permission denied: the picker throws, then Capture is tapped.
    const channel = MethodChannel('plugins.flutter.io/image_picker');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (_) async => throw PlatformException(code: 'camera_access_denied'),
        );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    await _shoot(
      t,
      'semen_test_denied',
      SemenTestPage(flowState: TestFlowState(phLevel: 7.2)),
      settle: false,
      beforeShot: () async {
        await t.runAsync(() async {
          await t.tap(find.text('Capture'));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await t.pump();
      },
    );
  });
  testWidgets('maps', (t) async {
    // Fakes and stub tiles: no plugin channel and no network. Tiles are
    // transparent, so the map shows its background colour and the markers.
    await _shoot(
      t,
      'maps',
      _Pushed(FindHospitalPage(tileProvider: StubTileProvider())),
      settle: true,
    );
  });
}

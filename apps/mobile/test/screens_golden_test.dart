@Tags(['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/main_shell.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/features/auth/presentation/login_page.dart';
import 'package:zmen_mobile/features/auth/presentation/signup_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/call_doctor_page.dart';
import 'package:zmen_mobile/features/help/presentation/help_page.dart';
import 'package:zmen_mobile/features/legal/presentation/privacy_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';
import 'package:zmen_mobile/features/auth/presentation/verify_email_screen.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';
import 'package:zmen_mobile/features/legal/presentation/terms_page.dart';
import 'package:zmen_mobile/features/profile/presentation/edit_profile_page.dart';
import 'package:zmen_mobile/features/test/presentation/ph_test_page.dart';
import 'package:zmen_mobile/features/test/presentation/semen_test_page.dart';
import 'package:zmen_mobile/features/test/domain/test_flow_state.dart';
import 'package:zmen_mobile/features/test/presentation/start_test_page.dart';
import 'package:zmen_mobile/features/test/presentation/test_result_page.dart';
import 'package:zmen_mobile/features/test/presentation/viscosity_test_page.dart';

import 'helpers/bundled_fonts.dart';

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
/// cache, located relative to the running Dart executable so this works on any
/// machine rather than only where the SDK happens to live here.
Future<void> _loadFonts() async {
  // The app's own fonts (PlusJakartaSans, Inter), straight from the asset
  // bundle so the harness and the pubspec cannot drift apart. First, so the
  // early return below for a missing SDK font cache cannot skip it.
  await loadBundledFonts();

  // `flutter test` ships no fonts, so text renders as filled boxes unless the
  // families the app asks for are registered. Roboto and the Material icon
  // font are taken from the Flutter SDK's own cache. The layout of that cache
  // relative to the Dart executable differs between SDK installs, so several
  // candidates are tried rather than assuming one.
  final exe = Directory(File(Platform.resolvedExecutable).parent.path);
  final candidates = <Directory>[
    exe.parent.parent, // <flutter>/bin/cache  (dart-sdk/bin/dart)
    exe.parent.parent.parent,
    exe.parent,
  ];

  Directory? fonts;
  for (final base in candidates) {
    final dir = Directory('${base.path}/artifacts/material_fonts');
    if (dir.existsSync()) {
      fonts = dir;
      break;
    }
  }

  if (fonts == null) {
    // Loud on purpose: silently falling back produces box-glyph screenshots
    // that look like a rendering bug rather than a missing font.
    // ignore: avoid_print
    print('WARNING: material_fonts not found; text will render as boxes.');
    return;
  }

  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    var added = 0;
    for (final file in files) {
      final f = File('${fonts!.path}/$file');
      if (!f.existsSync()) continue;
      // Synchronous read wrapped in a completed Future: testWidgets runs in
      // a fake-async zone where real async I/O never settles.
      loader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
      added++;
    }
    if (added > 0) await loader.load();
  }

  await load('Roboto', [
    'roboto-regular.ttf',
    'roboto-medium.ttf',
    'roboto-bold.ttf',
    'roboto-black.ttf',
  ]);
  await load('MaterialIcons', ['materialicons-regular.otf']);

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

Future<void> _shoot(
  WidgetTester tester,
  String name,
  Widget page, {
  Size size = const Size(393, 852), // the design's reference frame
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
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

  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  // Once for the suite, outside any test's fake-async zone.
  setUpAll(_loadFonts);

  testWidgets('login', (t) => _shoot(t, 'login', const LoginPage()));
  testWidgets('signup', (t) => _shoot(t, 'signup', const SignUpPage()));
  testWidgets('shell_home', (t) => _shoot(t, 'shell_home', const MainShell()));
  testWidgets(
    'start_test',
    (t) => _shoot(t, 'start_test', const StartTestPage()),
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
    (t) => _shoot(t, 'call_doctor', const CallDoctorPage()),
  );
  testWidgets('help', (t) => _shoot(t, 'help', const HelpPage()));
  testWidgets(
    'account',
    (t) => _shoot(t, 'account', const AccountSettingsPage()),
  );
  testWidgets('privacy', (t) => _shoot(t, 'privacy', const PrivacyPage()));
  testWidgets('terms', (t) => _shoot(t, 'terms', const TermsPage()));
  testWidgets(
    'edit_profile',
    (t) => _shoot(t, 'edit_profile', const EditProfilePage()),
  );
  testWidgets('history', (t) => _shoot(t, 'history', const HistoryPage()));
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
  testWidgets('maps', (t) async {
    // The location plugin never answers in a test, so the screen would sit on
    // a spinner forever. Answering "denied" captures the state a user
    // actually meets when they decline the permission prompt.
    const channel = MethodChannel('flutter.baseflow.com/geolocator');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'isLocationServiceEnabled':
              return true;
            case 'checkPermission':
            case 'requestPermission':
              return 0; // LocationPermission.denied
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );

    await _shoot(t, 'maps', const FindHospitalPage(), settle: false);
  });
}

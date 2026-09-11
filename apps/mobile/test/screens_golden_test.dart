@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/main_shell.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/features/auth/presentation/login_page.dart';
import 'package:zmen_mobile/features/auth/presentation/signup_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/call_doctor_page.dart';
import 'package:zmen_mobile/features/help/presentation/help_page.dart';
import 'package:zmen_mobile/features/legal/presentation/privacy_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';
import 'package:zmen_mobile/features/test/domain/test_flow_state.dart';
import 'package:zmen_mobile/features/test/presentation/start_test_page.dart';
import 'package:zmen_mobile/features/test/presentation/test_result_page.dart';
import 'package:zmen_mobile/features/test/presentation/viscosity_test_page.dart';

/// Renders each screen to a PNG so the layout can be reviewed without a
/// device. Run with:
///
///     flutter test test/screens_golden_test.dart --update-goldens --run-skipped
///
/// These are review artifacts, not assertions about pixels — they are tagged
/// `golden` so a normal `flutter test` run skips them and they cannot fail CI
/// over a font-rendering difference.
Future<void> _shoot(
  WidgetTester tester,
  String name,
  Widget page, {
  Size size = const Size(393, 852), // the design's reference frame
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(theme: AppTheme.light, home: page, debugShowCheckedModeBanner: false),
  );
  await tester.pump(const Duration(milliseconds: 400));

  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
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
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/features/auth/presentation/login_page.dart';
import 'package:zmen_mobile/features/auth/presentation/signup_page.dart';
import 'package:zmen_mobile/features/auth/presentation/verify_email_screen.dart';
import 'package:zmen_mobile/features/test/domain/test_flow_state.dart';
import 'package:zmen_mobile/features/test/presentation/finished_test_page.dart';

import 'helpers/fake_app_services.dart';

/// ELE-42 QA gaps: the Resend path of Verify (the neutral note, the swap from
/// the error note), the FinishedTest save-error note, and the outlined
/// navigation buttons that replaced the ghost variant on Login and Sign Up.

Future<void> _pump(WidgetTester tester, Widget page) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: page,
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('Resend email shows the neutral notice, not the error one', (
    tester,
  ) async {
    await _pump(tester, const VerifyEmailScreen());

    await tester.tap(find.text('Resend email'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.byKey(const Key('app-notice-info')), findsOneWidget);
    expect(find.byKey(const Key('app-notice-error')), findsNothing);
    expect(find.text('Verification email sent.'), findsOneWidget);
    expect(find.byType(InfoNote), findsNothing);
    expect(find.textContaining('Not verified yet'), findsNothing);
  });

  // ELE-130: there is no "I've verified" button to raise "Not verified yet"
  // any more; Resend while the automatic checks run shows only the info note.
  testWidgets(
    'Resend while waiting for verification shows only the info notice',
    (tester) async {
      await _pump(tester, const VerifyEmailScreen());

      // A few automatic checks pass without any notice.
      await tester.pump(const Duration(seconds: 7));
      expect(find.byType(SnackBar), findsNothing);

      await tester.tap(find.text('Resend email'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));

      expect(find.textContaining('Not verified yet'), findsNothing);
      expect(find.byKey(const Key('app-notice-error')), findsNothing);
      expect(find.byKey(const Key('app-notice-info')), findsOneWidget);
      expect(find.text('Verification email sent.'), findsOneWidget);
    },
  );

  Future<void> pumpFinished(
    WidgetTester tester,
    FakeProAssessmentRepository repo,
  ) async {
    tester.view.physicalSize = const Size(393, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) =>
            withFakeServices(child!, assessments: repo),
        home: FinishedTestPage(
          flowState: TestFlowState(
            phLevel: 7.2,
            spermConcentration: 61,
            viscosity: 45,
          ),
          classificationResult: 'Normal',
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
  }

  const failure = 'Could not save to History: Bad state: offline';

  testWidgets('a failed save on FinishedTest is a notice with Retry', (
    tester,
  ) async {
    final repo = FakeProAssessmentRepository(saveError: StateError('offline'));
    await pumpFinished(tester, repo);

    expect(find.byKey(const Key('app-notice-error')), findsOneWidget);
    expect(find.text(failure), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byType(InfoNote), findsNothing);
    // The result stays reachable.
    expect(find.text('View Results'), findsOneWidget);
  });

  testWidgets('Retry saves again and clears the notice on success', (
    tester,
  ) async {
    final repo = FakeProAssessmentRepository(saveError: StateError('offline'));
    await pumpFinished(tester, repo);

    repo.saveError = null;
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    expect(repo.saved, hasLength(1));
    expect(find.text(failure), findsNothing);
    expect(find.text('View Results'), findsOneWidget);
  });

  testWidgets('a second failed Retry shows the notice again', (tester) async {
    final repo = FakeProAssessmentRepository(saveError: StateError('offline'));
    await pumpFinished(tester, repo);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 800));

    expect(repo.saved, isEmpty);
    expect(find.text(failure), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('View Results after a failed save repeats it once, no Retry', (
    tester,
  ) async {
    final repo = FakeProAssessmentRepository(saveError: StateError('offline'));
    await pumpFinished(tester, repo);

    await tester.tap(find.text('View Results'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.text('Reports'), findsOneWidget);
    expect(find.text(failure), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('Login Sign Up and SignUp Log In stay navigation buttons', (
    tester,
  ) async {
    await _pump(tester, const LoginPage());
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
    expect(find.byType(SignUpPage), findsOneWidget);

    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();
    expect(find.byType(SignUpPage), findsNothing);
    expect(find.byType(LoginPage), findsOneWidget);
  });
}

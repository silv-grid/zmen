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

Color? _fill(WidgetTester tester, Finder note) =>
    (tester
                .widget<DecoratedBox>(
                  find
                      .descendant(of: note, matching: find.byType(DecoratedBox))
                      .first,
                )
                .decoration
            as BoxDecoration)
        .color;

bool _isLive(WidgetTester tester, Finder note, String text) => tester
    .getSemantics(find.descendant(of: note, matching: find.text(text)))
    .getSemanticsData()
    .flagsCollection
    .isLiveRegion;

void main() {
  final scheme = AppTheme.light.colorScheme;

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

  testWidgets(
    'Resend after "Not verified yet" swaps the error for the notice',
    (tester) async {
      await _pump(tester, const VerifyEmailScreen());

      await tester.tap(find.text("I've verified"));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.byKey(const Key('app-notice-error')), findsOneWidget);
      expect(find.textContaining('Not verified yet'), findsOneWidget);

      await tester.tap(find.text('Resend email'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 800));

      expect(find.textContaining('Not verified yet'), findsNothing);
      expect(find.byKey(const Key('app-notice-info')), findsOneWidget);
      expect(find.text('Verification email sent.'), findsOneWidget);
    },
  );

  testWidgets('a failed save on FinishedTest shows an error note', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: withFakeServices(
          FinishedTestPage(
            flowState: TestFlowState(
              phLevel: 7.2,
              spermConcentration: 61,
              viscosity: 45,
            ),
            classificationResult: 'Normal',
          ),
          assessments: FakeProAssessmentRepository(
            saveError: StateError('offline'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final note = find.byType(InfoNote);
    expect(note, findsOneWidget);
    const text = 'Could not save to History: Bad state: offline';
    expect(find.text(text), findsOneWidget);
    expect(_fill(tester, note), scheme.errorContainer);
    expect(_isLive(tester, note, text), isTrue);
    handle.dispose();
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

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/auth_gate.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/repositories/auth_repository.dart';
import 'package:zmen_mobile/features/auth/presentation/signup_page.dart';
import 'package:zmen_mobile/features/auth/presentation/verify_email_screen.dart';

import 'helpers/fake_app_services.dart';

/// ELE-134 (QA): sign-up errors with no account keep the page usable and show
/// the auth message (or the fallback); Resend never stays stuck on a spinner.
class _User extends Fake implements User {
  @override
  bool get emailVerified => false;
  @override
  String get uid => 'uid-134-qa';
  @override
  String? get email => 'qa@example.com';
  @override
  String? get displayName => 'qa';
}

class _Repo extends AuthRepository {
  _Repo({this.signUpError});

  final Object? signUpError;
  final changes = StreamController<User?>.broadcast();
  User? user;
  int signUps = 0;
  int resends = 0;

  /// When set, Resend waits on it; completing with an error fails it.
  Completer<void>? resendGate;

  @override
  Stream<User?> get userChanges => changes.stream;
  @override
  User? get currentUser => user;

  @override
  Future<void> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    signUps++;
    if (signUpError != null) throw signUpError!;
  }

  @override
  Future<bool> reloadAndCheckVerified() async => false;

  @override
  Future<void> resendVerificationEmail() async {
    resends++;
    if (resendGate != null) await resendGate!.future;
  }

  @override
  Future<void> signOut() async {}
}

final _nav = GlobalKey<NavigatorState>();

Future<void> _openSignUp(WidgetTester tester, _Repo repo) async {
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: _nav,
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: AuthGate(auth: repo),
    ),
  );
  await tester.pump();
  repo.changes.add(null);
  await tester.pump();
  _nav.currentState!.push(
    MaterialPageRoute<void>(builder: (_) => SignUpPage(auth: repo)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Finder _inSignUp(Finder f) =>
    find.descendant(of: find.byType(SignUpPage), matching: f);

Future<void> _fillAndSubmit(WidgetTester tester) async {
  final fields = _inSignUp(find.byType(TextField));
  await tester.enterText(fields.at(0), 'qa');
  await tester.enterText(fields.at(1), 'qa@example.com');
  await tester.enterText(fields.at(2), 'secret1');
  await tester.enterText(fields.at(3), 'secret1');
  await _tapSignUp(tester);
}

Future<void> _tapSignUp(WidgetTester tester) async {
  await tester.tap(_inSignUp(find.text('Sign Up')));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

PrimaryButton _signUpButton(WidgetTester tester) => tester.widget<PrimaryButton>(
  _inSignUp(find.widgetWithText(PrimaryButton, 'Sign Up')),
);

void main() {
  group('sign-up with no account created', () {
    testWidgets('an auth error shows its own message and the page stays', (
      tester,
    ) async {
      final repo = _Repo(
        signUpError: FirebaseAuthException(
          code: 'email-already-in-use',
          message: 'The email address is already in use by another account.',
        ),
      );
      await _openSignUp(tester, repo);
      await _fillAndSubmit(tester);

      expect(tester.takeException(), isNull);
      expect(find.byType(SignUpPage), findsOneWidget);
      expect(
        find.text('The email address is already in use by another account.'),
        findsOneWidget,
      );
      expect(find.text('Sign up failed. Try again.'), findsNothing);
      expect(_signUpButton(tester).loading, isFalse);
    });

    testWidgets('an auth error with no message falls back to "Sign up failed. '
        'Try again."', (tester) async {
      final repo = _Repo(
        signUpError: FirebaseAuthException(code: 'internal-error'),
      );
      await _openSignUp(tester, repo);
      await _fillAndSubmit(tester);

      expect(find.byType(SignUpPage), findsOneWidget);
      expect(find.byKey(const Key('app-notice-error')), findsOneWidget);
      expect(find.text('Sign up failed. Try again.'), findsOneWidget);
    });

    testWidgets('a plain exception: notice, then a second tap tries again', (
      tester,
    ) async {
      final repo = _Repo(signUpError: StateError('network down'));
      await _openSignUp(tester, repo);
      await _fillAndSubmit(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('Sign up failed. Try again.'), findsOneWidget);
      expect(find.byType(VerifyEmailScreen), findsNothing);
      expect(_signUpButton(tester).loading, isFalse);

      await _tapSignUp(tester);
      expect(repo.signUps, 2);
      expect(find.text('Sign up failed. Try again.'), findsOneWidget);
    });
  });

  group('Resend', () {
    Future<void> pumpVerify(WidgetTester tester, _Repo repo) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: VerifyEmailScreen(auth: repo),
        ),
      );
      await tester.pump();
    }

    testWidgets('while sending: spinner, announced as loading, extra taps '
        'ignored; an error then stops the spinner', (tester) async {
      final repo = _Repo()
        ..user = _User()
        ..resendGate = Completer<void>();
      await pumpVerify(tester, repo);

      await tester.tap(find.text('Resend email'));
      await tester.pump();
      expect(find.text('Resend email'), findsNothing);
      expect(find.bySemanticsLabel('Resend email, loading'), findsOneWidget);
      final button = find.ancestor(
        of: find.bySemanticsLabel('Resend email, loading'),
        matching: find.byType(TextButton),
      );
      expect(tester.widget<TextButton>(button).onPressed, isNull);
      await tester.tap(button, warnIfMissed: false);
      await tester.pump();
      expect(repo.resends, 1);

      repo.resendGate!.completeError(
        FirebaseAuthException(code: 'too-many-requests'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull);
      expect(find.text('Resend email'), findsOneWidget);
      expect(find.bySemanticsLabel('Resend email, loading'), findsNothing);
      expect(find.text('Could not resend. Try again later.'), findsOneWidget);
    });

    testWidgets('a non-Firebase error is handled the same way', (tester) async {
      final repo = _Repo()
        ..user = _User()
        ..resendGate = Completer<void>();
      await pumpVerify(tester, repo);

      await tester.tap(find.text('Resend email'));
      await tester.pump();
      repo.resendGate!.completeError(Exception('socket closed'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull);
      expect(find.text('Could not resend. Try again later.'), findsOneWidget);

      // Usable again, and a success replaces the error notice.
      repo.resendGate = null;
      await tester.tap(find.text('Resend email'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(repo.resends, 2);
      expect(find.text('Verification email sent.'), findsOneWidget);
      expect(find.text('Could not resend. Try again later.'), findsNothing);
    });
  });
}

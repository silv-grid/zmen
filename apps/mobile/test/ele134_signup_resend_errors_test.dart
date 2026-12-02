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

/// ELE-134 (F-19, F-21): errors other than a FirebaseAuthException during
/// sign-up, and any error from Resend, must not leave the page stuck.
class _FakeUser extends Fake implements User {
  @override
  bool get emailVerified => false;
  @override
  String get uid => 'uid-134';
  @override
  String? get email => 'ada@example.com';
  @override
  String? get displayName => 'ada';
}

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository({
    this.createsAccount = true,
    this.signUpError,
    this.resendError,
  });

  /// Whether signUp creates the account before [signUpError] is thrown.
  final bool createsAccount;
  final Object? signUpError;
  final Object? resendError;

  final changes = StreamController<User?>.broadcast();
  User? user;
  int resends = 0;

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
    if (createsAccount) {
      user = _FakeUser();
      changes.add(user);
    }
    if (signUpError != null) throw signUpError!;
  }

  @override
  Future<bool> reloadAndCheckVerified() async => false;

  @override
  Future<void> resendVerificationEmail() async {
    resends++;
    if (resendError != null) throw resendError!;
  }

  @override
  Future<void> signOut() async {
    user = null;
    changes.add(null);
  }
}

final _navigator = GlobalKey<NavigatorState>();

final _firestoreDenied = FirebaseException(
  plugin: 'cloud_firestore',
  code: 'permission-denied',
  message: 'Missing or insufficient permissions.',
);

Future<void> _openSignUp(WidgetTester tester, _FakeAuthRepository repo) async {
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: _navigator,
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: AuthGate(auth: repo),
    ),
  );
  await tester.pump();
  repo.changes.add(null);
  await tester.pump();
  _navigator.currentState!.push(
    MaterialPageRoute<void>(builder: (_) => SignUpPage(auth: repo)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Finder _inSignUp(Finder matching) =>
    find.descendant(of: find.byType(SignUpPage), matching: matching);

Future<void> _signUp(WidgetTester tester) async {
  final fields = _inSignUp(find.byType(TextField));
  await tester.enterText(fields.at(0), 'ada');
  await tester.enterText(fields.at(1), 'ada@example.com');
  await tester.enterText(fields.at(2), 'secret1');
  await tester.enterText(fields.at(3), 'secret1');
  await tester.tap(_inSignUp(find.text('Sign Up')));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _pumpVerify(WidgetTester tester, _FakeAuthRepository repo) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: VerifyEmailScreen(auth: repo),
    ),
  );
  await tester.pump();
}

void main() {
  group('F-19 sign-up', () {
    testWidgets('a non-auth error after the account exists closes to Verify '
        'Email', (tester) async {
      final repo = _FakeAuthRepository(signUpError: _firestoreDenied);
      await _openSignUp(tester, repo);

      await _signUp(tester);

      expect(tester.takeException(), isNull);
      expect(find.byType(SignUpPage), findsNothing);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
    });

    testWidgets('an auth error after the account exists also closes to Verify '
        'Email', (tester) async {
      final repo = _FakeAuthRepository(
        signUpError: FirebaseAuthException(
          code: 'too-many-requests',
          message: 'Too many requests.',
        ),
      );
      await _openSignUp(tester, repo);

      await _signUp(tester);

      expect(find.byType(SignUpPage), findsNothing);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
    });

    testWidgets('a non-auth error with no account stays with a notice', (
      tester,
    ) async {
      final repo = _FakeAuthRepository(
        createsAccount: false,
        signUpError: _firestoreDenied,
      );
      await _openSignUp(tester, repo);

      await _signUp(tester);

      expect(tester.takeException(), isNull);
      expect(find.byType(SignUpPage), findsOneWidget);
      expect(find.byKey(const Key('app-notice-error')), findsOneWidget);
      expect(find.text('Sign up failed. Try again.'), findsOneWidget);
      // The button works again.
      final button = tester.widget<PrimaryButton>(
        _inSignUp(find.widgetWithText(PrimaryButton, 'Sign Up')),
      );
      expect(button.loading, isFalse);
    });
  });

  group('F-21 resend', () {
    testWidgets('an error stops the spinner, shows a notice and the button '
        'works again', (tester) async {
      final repo = _FakeAuthRepository(
        resendError: FirebaseAuthException(
          code: 'too-many-requests',
          message: 'We have blocked all requests from this device.',
        ),
      )..user = _FakeUser();
      await _pumpVerify(tester, repo);

      await tester.tap(find.text('Resend email'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('app-notice-error')), findsOneWidget);
      expect(find.text('Could not resend. Try again later.'), findsOneWidget);
      expect(find.text('Verification email sent.'), findsNothing);
      expect(find.text('Resend email'), findsOneWidget);

      await tester.tap(find.text('Resend email'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(repo.resends, 2);
    });

    testWidgets('a success still shows the sent notice', (tester) async {
      final repo = _FakeAuthRepository()..user = _FakeUser();
      await _pumpVerify(tester, repo);

      await tester.tap(find.text('Resend email'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Verification email sent.'), findsOneWidget);
      expect(repo.resends, 1);
    });
  });
}

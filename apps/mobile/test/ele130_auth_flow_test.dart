import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/auth_gate.dart';
import 'package:zmen_mobile/core/router/main_shell.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/repositories/auth_repository.dart';
import 'package:zmen_mobile/features/auth/presentation/login_page.dart';
import 'package:zmen_mobile/features/auth/presentation/signup_page.dart';
import 'package:zmen_mobile/features/auth/presentation/verify_email_screen.dart';

import 'helpers/fake_app_services.dart';

/// ELE-130: sign-up lands on Verify Email at once, and Verify Email checks
/// the verification on its own (timer + app resume) and moves to Home.
class _FakeUser extends Fake implements User {
  bool verified = false;

  @override
  bool get emailVerified => verified;
  @override
  String get uid => 'uid-130';
  @override
  String? get email => 'ada@example.com';
  @override
  String? get displayName => 'ada';
}

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository({this.signUpError});

  final FirebaseAuthException? signUpError;
  final changes = StreamController<User?>.broadcast();
  _FakeUser? user;

  /// When set, reloadAndCheckVerified waits for it (to test overlap).
  Completer<void>? gate;
  int checks = 0;
  int inFlight = 0;
  int maxInFlight = 0;

  /// Whether a reload that verifies pushes the user on [userChanges]. The
  /// gate must not rely on it.
  bool emitOnReload = false;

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
    if (signUpError != null) throw signUpError!;
    user = _FakeUser();
    changes.add(user);
  }

  @override
  Future<bool> reloadAndCheckVerified() async {
    checks++;
    inFlight++;
    if (inFlight > maxInFlight) maxInFlight = inFlight;
    try {
      if (gate != null) await gate!.future;
      final verified = user?.emailVerified ?? false;
      if (verified && emitOnReload) changes.add(user);
      return verified;
    } finally {
      inFlight--;
    }
  }

  @override
  Future<void> resendVerificationEmail() async {}

  @override
  Future<void> signOut() async {
    user = null;
    changes.add(null);
  }
}

final _navigator = GlobalKey<NavigatorState>();

Future<void> _pumpGate(WidgetTester tester, _FakeAuthRepository repo) async {
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: _navigator,
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: AuthGate(auth: repo),
    ),
  );
  await tester.pump();
}

Future<void> _pumpVerify(
  WidgetTester tester,
  _FakeAuthRepository repo, {
  VoidCallback? onVerified,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: VerifyEmailScreen(auth: repo, onVerified: onVerified),
    ),
  );
  await tester.pump();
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
  await tester.pump(const Duration(milliseconds: 400));
}

/// Signs in an unverified user through the stream, so the gate shows Verify.
Future<_FakeUser> _signInUnverified(
  WidgetTester tester,
  _FakeAuthRepository repo,
) async {
  final user = _FakeUser();
  repo.user = user;
  repo.changes.add(user);
  await tester.pump();
  await tester.pump();
  expect(find.byType(VerifyEmailScreen), findsOneWidget);
  return user;
}

void main() {
  group('sign-up', () {
    testWidgets('a successful sign-up closes the page and shows Verify Email', (
      tester,
    ) async {
      final repo = _FakeAuthRepository();
      await _pumpGate(tester, repo);
      repo.changes.add(null);
      await tester.pump();
      expect(find.byType(LoginPage), findsOneWidget);

      _navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => SignUpPage(auth: repo)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(SignUpPage), findsOneWidget);

      await _signUp(tester);
      // Let the pop transition finish.
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(SignUpPage), findsNothing);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
    });

    testWidgets('a failed sign-up stays on the page with the notice', (
      tester,
    ) async {
      final repo = _FakeAuthRepository(
        signUpError: FirebaseAuthException(
          code: 'email-already-in-use',
          message: 'The email address is already in use.',
        ),
      );
      await _pumpGate(tester, repo);
      repo.changes.add(null);
      await tester.pump();

      _navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => SignUpPage(auth: repo)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await _signUp(tester);
      await tester.pump(const Duration(milliseconds: 800));

      expect(find.byType(SignUpPage), findsOneWidget);
      expect(find.byKey(const Key('app-notice-error')), findsOneWidget);
      expect(find.text('The email address is already in use.'), findsOneWidget);
    });
  });

  group('gate', () {
    testWidgets('a null user from the stream shows Login', (tester) async {
      final repo = _FakeAuthRepository();
      await _pumpGate(tester, repo);
      await _signInUnverified(tester, repo);

      await repo.signOut();
      await tester.pump();
      await tester.pump();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(VerifyEmailScreen), findsNothing);
    });

    testWidgets('the auto-check moves to Home once verified, with no stream '
        'emission', (tester) async {
      final repo = _FakeAuthRepository();
      await _pumpGate(tester, repo);
      final user = await _signInUnverified(tester, repo);

      await tester.pump(const Duration(seconds: 3));
      expect(find.byType(VerifyEmailScreen), findsOneWidget);

      user.verified = true;
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();

      expect(find.byType(VerifyEmailScreen), findsNothing);
      expect(find.byType(MainShell), findsOneWidget);
    });

    testWidgets('the auto-check moves to Home when the stream emits too', (
      tester,
    ) async {
      final repo = _FakeAuthRepository()..emitOnReload = true;
      await _pumpGate(tester, repo);
      final user = await _signInUnverified(tester, repo);

      user.verified = true;
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();

      expect(find.byType(MainShell), findsOneWidget);
    });
  });

  group('verify email auto-check', () {
    testWidgets('has no "I\'ve verified" button and no waiting hint', (
      tester,
    ) async {
      final repo = _FakeAuthRepository()..user = _FakeUser();
      await _pumpVerify(tester, repo);

      expect(find.text("I've verified"), findsNothing);
      // ELE-141: the waiting hint is gone.
      expect(find.text('Waiting for verification'), findsNothing);
      expect(find.text('Resend email'), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);
      expect(
        find.textContaining('This page continues on its own.'),
        findsOneWidget,
      );
    });

    testWidgets('checks every 3 s and shows no notice while unverified', (
      tester,
    ) async {
      final repo = _FakeAuthRepository()..user = _FakeUser();
      await _pumpVerify(tester, repo);
      expect(repo.checks, 0);

      await tester.pump(const Duration(seconds: 3));
      expect(repo.checks, 1);
      await tester.pump(const Duration(seconds: 3));
      expect(repo.checks, 2);
      await tester.pump(const Duration(milliseconds: 800));

      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('calls onVerified once and stops checking', (tester) async {
      final user = _FakeUser()..verified = true;
      final repo = _FakeAuthRepository()..user = user;
      var verified = 0;
      await _pumpVerify(tester, repo, onVerified: () => verified++);

      await tester.pump(const Duration(seconds: 3));
      expect(verified, 1);
      final checks = repo.checks;

      await tester.pump(const Duration(seconds: 9));
      expect(repo.checks, checks);
      expect(verified, 1);
    });

    testWidgets('the timer stops on dispose', (tester) async {
      final repo = _FakeAuthRepository()..user = _FakeUser();
      await _pumpVerify(tester, repo);
      await tester.pump(const Duration(seconds: 3));
      expect(repo.checks, 1);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 9));

      expect(repo.checks, 1);
    });

    testWidgets('returning to the foreground checks at once', (tester) async {
      final repo = _FakeAuthRepository()..user = _FakeUser();
      await _pumpVerify(tester, repo);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      // No checks while in the background.
      await tester.pump(const Duration(seconds: 9));
      expect(repo.checks, 0);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(repo.checks, 1);

      // The periodic check runs again after resuming.
      await tester.pump(const Duration(seconds: 3));
      expect(repo.checks, 2);
    });

    testWidgets('checks never overlap', (tester) async {
      final repo = _FakeAuthRepository()
        ..user = _FakeUser()
        ..gate = Completer<void>();
      await _pumpVerify(tester, repo);

      await tester.pump(const Duration(seconds: 3));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 9));

      expect(repo.checks, 1);
      expect(repo.maxInFlight, 1);

      repo.gate!.complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect(repo.checks, 2);
      expect(repo.maxInFlight, 1);
    });
  });
}

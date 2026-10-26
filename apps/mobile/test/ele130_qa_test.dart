import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/auth_gate.dart';
import 'package:zmen_mobile/core/router/main_shell.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/repositories/auth_repository.dart';
import 'package:zmen_mobile/features/auth/presentation/login_page.dart';
import 'package:zmen_mobile/features/auth/presentation/signup_page.dart';
import 'package:zmen_mobile/features/auth/presentation/verify_email_screen.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/fake_app_services.dart';

/// ELE-130 QA gaps: sign-up from a deeper stack, Sign out and Resend on the
/// auto-checking Verify Email, no checks while paused, a verify in the mail
/// app picked up on resume, one subscription across gate rebuilds, a
/// double-tapped Sign Up, many silent false checks, a check still in flight
/// when the screen goes away, and the layout at small sizes and large text.
class _User extends Fake implements User {
  bool verified = false;

  @override
  bool get emailVerified => verified;
  @override
  String get uid => 'uid-qa-130';
  @override
  String? get email => 'qa@example.com';
  @override
  String? get displayName => 'qa';
}

class _Repo extends AuthRepository {
  final changes = StreamController<User?>.broadcast();
  _User? user;

  int subscriptions = 0;
  int checks = 0;
  int signUps = 0;
  int resends = 0;

  /// When set, signUp and reloadAndCheckVerified wait for it.
  Completer<void>? signUpGate;
  Completer<void>? checkGate;

  /// Mimics FlutterFire: userChanges emits after every reload.
  bool emitOnEveryReload = false;

  @override
  Stream<User?> get userChanges {
    subscriptions++;
    return changes.stream;
  }

  @override
  User? get currentUser => user;

  @override
  Future<void> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    signUps++;
    if (signUpGate != null) await signUpGate!.future;
    user = _User();
    changes.add(user);
  }

  @override
  Future<bool> reloadAndCheckVerified() async {
    checks++;
    if (checkGate != null) await checkGate!.future;
    if (emitOnEveryReload) changes.add(user);
    return user?.emailVerified ?? false;
  }

  @override
  Future<void> resendVerificationEmail() async => resends++;

  @override
  Future<void> signOut() async {
    user = null;
    changes.add(null);
  }
}

final _navigator = GlobalKey<NavigatorState>();

Future<void> _pumpGate(WidgetTester tester, _Repo repo) async {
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

Future<void> _settleRoute(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

Future<_User> _showVerify(WidgetTester tester, _Repo repo) async {
  final user = _User();
  repo.user = user;
  repo.changes.add(user);
  await tester.pump();
  await tester.pump();
  expect(find.byType(VerifyEmailScreen), findsOneWidget);
  return user;
}

Finder _inSignUp(Finder matching) =>
    find.descendant(of: find.byType(SignUpPage), matching: matching);

Future<void> _fillSignUp(WidgetTester tester) async {
  final fields = _inSignUp(find.byType(TextField));
  await tester.enterText(fields.at(0), 'qa');
  await tester.enterText(fields.at(1), 'qa@example.com');
  await tester.enterText(fields.at(2), 'secret1');
  await tester.enterText(fields.at(3), 'secret1');
}

void _lifecycle(WidgetTester tester, List<AppLifecycleState> states) {
  for (final s in states) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
}

const _toBackground = [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
];
const _toForeground = [
  AppLifecycleState.hidden,
  AppLifecycleState.inactive,
  AppLifecycleState.resumed,
];

void main() {
  group('sign-up', () {
    testWidgets('from a deeper stack still lands on Verify Email', (
      tester,
    ) async {
      final repo = _Repo();
      await _pumpGate(tester, repo);
      repo.changes.add(null);
      await tester.pump();

      // Login -> some other page -> Sign Up.
      _navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('middle page')),
        ),
      );
      await _settleRoute(tester);
      _navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => SignUpPage(auth: repo)),
      );
      await _settleRoute(tester);

      await _fillSignUp(tester);
      await tester.tap(_inSignUp(find.text('Sign Up')));
      await _settleRoute(tester);

      expect(find.byType(SignUpPage), findsNothing);
      expect(find.text('middle page'), findsNothing);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
      expect(_navigator.currentState!.canPop(), isFalse);
    });

    testWidgets('a double-tapped Sign Up calls signUp once', (tester) async {
      final repo = _Repo()..signUpGate = Completer<void>();
      await _pumpGate(tester, repo);
      repo.changes.add(null);
      await tester.pump();
      _navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => SignUpPage(auth: repo)),
      );
      await _settleRoute(tester);
      await _fillSignUp(tester);

      final signUpButton = _inSignUp(find.byType(PrimaryButton)).first;
      // A human double tap: the second lands at least a frame later.
      await tester.tap(signUpButton);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(signUpButton, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(signUpButton, warnIfMissed: false);
      await tester.pump();
      expect(repo.signUps, 1);

      repo.signUpGate!.complete();
      await _settleRoute(tester);
      expect(repo.signUps, 1);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
    });
  });

  group('verify email', () {
    testWidgets('Sign out returns to Login and stops the checks', (
      tester,
    ) async {
      final repo = _Repo();
      await _pumpGate(tester, repo);
      await _showVerify(tester, repo);
      await tester.pump(const Duration(seconds: 3));
      expect(repo.checks, 1);

      await tester.tap(find.text('Sign out'));
      await tester.pump();
      await tester.pump();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(VerifyEmailScreen), findsNothing);
      await tester.pump(const Duration(seconds: 15));
      expect(repo.checks, 1);
      // A later resume does not wake a disposed screen either.
      _lifecycle(tester, _toBackground);
      _lifecycle(tester, _toForeground);
      await tester.pump(const Duration(seconds: 6));
      expect(repo.checks, 1);
    });

    testWidgets('Resend still sends and shows its notice', (tester) async {
      final repo = _Repo();
      await _pumpGate(tester, repo);
      await _showVerify(tester, repo);
      await tester.pump(const Duration(seconds: 4));

      await tester.tap(find.text('Resend email'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));

      expect(repo.resends, 1);
      expect(find.byKey(const Key('app-notice-info')), findsOneWidget);
      expect(find.text('Verification email sent.'), findsOneWidget);
      expect(find.byKey(const Key('app-notice-error')), findsNothing);
      // The automatic checks carry on after a resend.
      final before = repo.checks;
      await tester.pump(const Duration(seconds: 3));
      expect(repo.checks, before + 1);
    });

    testWidgets('no check runs while paused, however long', (tester) async {
      final repo = _Repo();
      await _pumpGate(tester, repo);
      final user = await _showVerify(tester, repo);

      _lifecycle(tester, _toBackground);
      // The user verifies in the mail app meanwhile.
      user.verified = true;
      await tester.pump(const Duration(minutes: 2));
      expect(repo.checks, 0);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
    });

    testWidgets('verifying in the mail app goes to Home at once on resume', (
      tester,
    ) async {
      final repo = _Repo();
      await _pumpGate(tester, repo);
      final user = await _showVerify(tester, repo);

      _lifecycle(tester, _toBackground);
      user.verified = true;
      await tester.pump(const Duration(seconds: 20));
      _lifecycle(tester, _toForeground);
      // No 3 s wait: the resume check alone gets there.
      await tester.pump();
      await tester.pump();

      expect(repo.checks, 1);
      expect(find.byType(VerifyEmailScreen), findsNothing);
      expect(find.byType(MainShell), findsOneWidget);
      await tester.pump(const Duration(seconds: 9));
      expect(repo.checks, 1);
    });

    testWidgets('only inactive (shade pulled) pauses and resumes the checks', (
      tester,
    ) async {
      final repo = _Repo();
      await _pumpGate(tester, repo);
      await _showVerify(tester, repo);

      _lifecycle(tester, [AppLifecycleState.inactive]);
      await tester.pump(const Duration(seconds: 9));
      expect(repo.checks, 0);
      _lifecycle(tester, [AppLifecycleState.resumed]);
      await tester.pump();
      expect(repo.checks, 1);
      await tester.pump(const Duration(seconds: 3));
      expect(repo.checks, 2);
    });

    testWidgets('many false results never show a notice', (tester) async {
      final repo = _Repo();
      await _pumpGate(tester, repo);
      await _showVerify(tester, repo);

      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(seconds: 3));
        if (i.isEven) {
          _lifecycle(tester, _toBackground);
          _lifecycle(tester, _toForeground);
        }
      }
      await tester.pump(const Duration(milliseconds: 800));

      expect(repo.checks, greaterThanOrEqualTo(20));
      expect(find.byType(SnackBar), findsNothing);
      expect(find.textContaining('Not verified'), findsNothing);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
    });

    testWidgets('a check still in flight when signed out does nothing', (
      tester,
    ) async {
      final repo = _Repo()..checkGate = Completer<void>();
      await _pumpGate(tester, repo);
      final user = await _showVerify(tester, repo);
      await tester.pump(const Duration(seconds: 3));
      expect(repo.checks, 1);

      await tester.tap(find.text('Sign out'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(LoginPage), findsOneWidget);

      // The reload resolves after the screen is gone, even as verified.
      user.verified = true;
      repo.checkGate!.complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));

      expect(tester.takeException(), isNull);
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(MainShell), findsNothing);
      expect(repo.checks, 1);
    });
  });

  group('gate', () {
    testWidgets('subscribes once across rebuilds and stream emissions', (
      tester,
    ) async {
      final repo = _Repo()..emitOnEveryReload = true;
      final rebuild = ValueNotifier(0);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: fakeServicesBuilder,
          home: ValueListenableBuilder<int>(
            valueListenable: rebuild,
            builder: (_, value, _) => AuthGate(auth: repo),
          ),
        ),
      );
      await tester.pump();
      await _showVerify(tester, repo);

      for (var i = 0; i < 5; i++) {
        rebuild.value++;
        await tester.pump(const Duration(seconds: 3));
      }

      expect(repo.subscriptions, 1);
      // Every reload emits, yet the screen keeps its state and its 3 s pace.
      expect(repo.checks, 5);
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
    });
  });

  group('layout', () {
    // The app's real fonts: the default test font is far wider and would
    // overflow 320x700 x1.5 where the app does not.
    setUpAll(loadBundledFonts);

    for (final (size, scale) in const [
      (Size(393, 852), 1.0),
      (Size(393, 852), 1.5),
      (Size(320, 700), 1.0),
      (Size(320, 700), 1.5),
    ]) {
      testWidgets('Verify Email fits at ${size.width.toInt()}x'
          '${size.height.toInt()} x$scale', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final repo = _Repo()..user = _User();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: VerifyEmailScreen(auth: repo),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));

        expect(tester.takeException(), isNull);
        final hint = tester.getRect(find.text('Waiting for verification'));
        final spinner = tester.getRect(find.byType(CircularProgressIndicator));
        final resend = tester.getRect(find.text('Resend email'));
        final signOut = tester.getRect(find.text('Sign out'));
        // Spinner beside the hint, vertically centred on it.
        expect(spinner.right, lessThan(hint.left));
        expect((spinner.center.dy - hint.center.dy).abs(), lessThan(2));
        // Hint above both buttons, all on screen.
        expect(hint.bottom, lessThan(resend.top));
        expect(resend.bottom, lessThan(signOut.top));
        expect(signOut.bottom, lessThanOrEqualTo(size.height));
        // Both buttons keep a 48 px tap target. ELE-135 made them text
        // buttons (they were outlined PrimaryButtons).
        for (final label in ['Resend email', 'Sign out']) {
          final button = find.ancestor(
            of: find.text(label),
            matching: find.byType(TextButton),
          );
          expect(tester.getSize(button.first).height, greaterThanOrEqualTo(48));
        }
      });
    }
  });
}

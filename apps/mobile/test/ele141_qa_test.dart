import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/auth_gate.dart';
import 'package:zmen_mobile/core/services/email_app_opener.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/repositories/auth_repository.dart';
import 'package:zmen_mobile/features/auth/presentation/login_page.dart';
import 'package:zmen_mobile/features/auth/presentation/verify_email_screen.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/fake_app_services.dart';

/// ELE-141 (QA): Verify Email has no spinner and no "Waiting for
/// verification" hint; "Open my email app" follows the body 40 px below
/// (24 px under 720 px of height). The ELE-130 auto-check is unchanged.
class _User extends Fake implements User {
  bool verified = false;
  @override
  bool get emailVerified => verified;
  @override
  String get uid => 'uid-141';
  @override
  String? get email => 'ada@example.com';
  @override
  String? get displayName => 'ada';
}

class _Repo extends AuthRepository {
  final changes = StreamController<User?>.broadcast();
  _User? user = _User();
  int checks = 0;

  @override
  Stream<User?> get userChanges => changes.stream;
  @override
  User? get currentUser => user;
  @override
  Future<bool> reloadAndCheckVerified() async {
    checks++;
    return user?.verified ?? false;
  }

  @override
  Future<void> resendVerificationEmail() async {}
  @override
  Future<void> signOut() async {
    user = null;
    changes.add(null);
  }
}

class _Opener implements EmailAppOpener {
  @override
  Future<bool> open() async => true;
}

const _body =
    'Open the link in the email we sent to ada@example.com. '
    'This page continues on its own.';

Future<void> _pump(
  WidgetTester tester, {
  _Repo? repo,
  VoidCallback? onVerified,
  Size size = const Size(393, 852),
  double scale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: VerifyEmailScreen(
        auth: repo ?? _Repo(),
        emailApp: _Opener(),
        onVerified: onVerified,
      ),
    ),
  );
  await tester.pump();
}

double _gap(WidgetTester tester) =>
    tester.getTopLeft(find.byType(PrimaryButton)).dy -
    tester.getBottomLeft(find.text(_body)).dy;

void main() {
  setUpAll(loadBundledFonts);

  group('no waiting hint', () {
    for (final (size, scale) in [
      (const Size(393, 852), 1.0),
      (const Size(320, 640), 1.0),
      (const Size(320, 700), 1.5),
    ]) {
      testWidgets('${size.width.toInt()}x${size.height.toInt()} x$scale: no '
          'spinner, no "Waiting" text, the settled screen', (tester) async {
        await _pump(tester, size: size, scale: scale);
        expect(tester.takeException(), isNull);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.byType(ProgressIndicator), findsNothing);
        expect(find.textContaining('Waiting'), findsNothing);
        expect(find.textContaining('waiting'), findsNothing);
        // Nothing animates any more, so the screen settles.
        await tester.pumpAndSettle();
        expect(find.text(_body), findsOneWidget);
      });
    }

    testWidgets('only the illustration, title and body sit above the main '
        'button', (tester) async {
      await _pump(tester);
      final top = tester.getTopLeft(find.byType(PrimaryButton)).dy;
      final above = tester
          .widgetList<Text>(find.byType(Text))
          .where((t) => t.data != null)
          .map((t) => t.data!)
          .where(
            (s) =>
                tester.getBottomLeft(find.text(s).first).dy <= top &&
                s != 'Open my email app',
          )
          .toSet();
      expect(above, {'1', 'Verify your email', _body});
    });
  });

  group('gap below the body', () {
    for (final (size, gap) in [
      (const Size(393, 852), 40.0),
      (const Size(393, 720), 40.0),
      (const Size(393, 719), 24.0),
      (const Size(320, 640), 24.0),
    ]) {
      testWidgets('${size.width.toInt()}x${size.height.toInt()}: $gap px', (
        tester,
      ) async {
        await _pump(tester, size: size);
        expect(_gap(tester), closeTo(gap, 0.01));
      });
    }

    testWidgets('the gap stays 40 px at text scale 2.0', (tester) async {
      await _pump(tester, scale: 2.0);
      expect(tester.takeException(), isNull);
      expect(_gap(tester), closeTo(40, 0.01));
    });
  });

  group('ELE-130 auto-check unchanged', () {
    testWidgets('every 3 s while visible, silent', (tester) async {
      final repo = _Repo();
      await _pump(tester, repo: repo);
      await tester.pump(const Duration(milliseconds: 2900));
      expect(repo.checks, 0);
      await tester.pump(const Duration(milliseconds: 100));
      expect(repo.checks, 1);
      await tester.pump(const Duration(seconds: 6));
      expect(repo.checks, 3);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('pauses in the background, checks at once on resume', (
      tester,
    ) async {
      final repo = _Repo();
      await _pump(tester, repo: repo);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 12));
      expect(repo.checks, 0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(repo.checks, 1);
      await tester.pump(const Duration(seconds: 3));
      expect(repo.checks, 2);
    });

    testWidgets('stops once verified, calling onVerified once', (
      tester,
    ) async {
      final repo = _Repo();
      var calls = 0;
      await _pump(tester, repo: repo, onVerified: () => calls++);
      await tester.pump(const Duration(seconds: 3));
      expect(repo.checks, 1);
      repo.user!.verified = true;
      await tester.pump(const Duration(seconds: 3));
      expect(calls, 1);
      final checks = repo.checks;
      await tester.pump(const Duration(seconds: 12));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 6));
      expect(repo.checks, checks);
      expect(calls, 1);
    });

    testWidgets('stops when disposed', (tester) async {
      final repo = _Repo();
      await _pump(tester, repo: repo);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
      expect(repo.checks, 1);
    });

    testWidgets('stops when the user signs out from the screen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final repo = _Repo()..user = null;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: fakeServicesBuilder,
          home: AuthGate(auth: repo),
        ),
      );
      await tester.pump();
      repo.user = _User();
      repo.changes.add(repo.user);
      await tester.pump();
      await tester.pump();
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(repo.checks, 1);

      await tester.tap(find.text('Sign out'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(VerifyEmailScreen), findsNothing);
      expect(find.byType(LoginPage), findsOneWidget);
      await tester.pump(const Duration(seconds: 12));
      expect(repo.checks, 1);
    });
  });
}

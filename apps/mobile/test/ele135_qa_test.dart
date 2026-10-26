import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/services/email_app_opener.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/repositories/auth_repository.dart';
import 'package:zmen_mobile/features/auth/presentation/verify_email_screen.dart';

import 'helpers/bundled_fonts.dart';

/// ELE-135 (QA): the centred Verify Email layout, compact below 720 px of
/// height, Open my email app with its fallback notice, and the ELE-130
/// auto-detect, Resend and Sign out unchanged.
class _User extends Fake implements User {
  _User(this._email);
  final String? _email;
  @override
  bool get emailVerified => false;
  @override
  String? get email => _email;
}

class _Repo extends AuthRepository {
  _Repo({String? email = 'a.very.long.address@example-clinic.com'})
    : user = _User(email);

  User? user;
  bool verified = false;
  int checks = 0;
  int signOuts = 0;

  @override
  User? get currentUser => user;
  @override
  Future<bool> reloadAndCheckVerified() async {
    checks++;
    return verified;
  }

  @override
  Future<void> resendVerificationEmail() async {}
  @override
  Future<void> signOut() async => signOuts++;
}

class _Opener implements EmailAppOpener {
  _Opener(this._open);
  final Future<bool> Function() _open;
  int opens = 0;
  @override
  Future<bool> open() {
    opens++;
    return _open();
  }
}

const _notice = 'No email app found. Open your email in a browser.';

Future<void> _pump(
  WidgetTester tester, {
  _Repo? repo,
  EmailAppOpener? opener,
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
        emailApp: opener ?? _Opener(() async => true),
        onVerified: onVerified,
      ),
    ),
  );
  await tester.pump();
}

Size _illustration(WidgetTester tester) =>
    tester.getSize(find.byKey(const Key('verify-email-illustration')));

void main() {
  setUpAll(loadBundledFonts);

  group('layout', () {
    testWidgets('393x852 x1.0: 128 px circle, centred column, Sign out at '
        'the bottom', (tester) async {
      await _pump(tester);
      expect(tester.takeException(), isNull);
      expect(_illustration(tester), const Size(128, 128));
      const centreX = 393 / 2;
      for (final text in [
        'Verify your email',
        'Open my email app',
        'Resend email',
      ]) {
        expect(
          tester.getCenter(find.text(text)).dx,
          closeTo(centreX, 1),
          reason: '$text centred',
        );
      }
      // The hint is centred as a group: spinner, gap, text.
      final spinner = find.descendant(
        of: find
            .ancestor(
              of: find.text('Waiting for verification'),
              matching: find.byType(Row),
            )
            .first,
        matching: find.byType(CircularProgressIndicator),
      );
      final hintLeft = tester.getTopLeft(spinner).dx;
      final hintRight = tester
          .getTopRight(find.text('Waiting for verification'))
          .dx;
      expect((hintLeft + hintRight) / 2, closeTo(centreX, 1));
      expect(
        tester.getCenter(find.byKey(const Key('verify-email-illustration'))).dx,
        closeTo(centreX, 0.5),
      );
      // Order: illustration, title, body, hint, main button, Resend.
      final ys = [
        tester.getTopLeft(find.byKey(const Key('verify-email-illustration'))).dy,
        tester.getTopLeft(find.text('Verify your email')).dy,
        tester.getTopLeft(find.textContaining('Open the link')).dy,
        tester.getTopLeft(find.text('Waiting for verification')).dy,
        tester.getTopLeft(find.text('Open my email app')).dy,
        tester.getTopLeft(find.text('Resend email')).dy,
      ];
      for (var i = 1; i < ys.length; i++) {
        expect(ys[i], greaterThan(ys[i - 1]));
      }
      // Main button: full width inside the gutters.
      final button = tester.getRect(
        find.ancestor(
          of: find.text('Open my email app'),
          matching: find.byType(PrimaryButton),
        ),
      );
      expect(button.left, closeTo(AppSpacing.pageGutter, 0.5));
      expect(button.right, closeTo(393 - AppSpacing.pageGutter, 0.5));
      expect(tester.getBottomLeft(find.text('Sign out')).dy, greaterThan(760));
    });

    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('320x700 x$scale: compact 104 px circle, no overflow, '
          'every action reachable', (tester) async {
        final repo = _Repo();
        await _pump(
          tester,
          repo: repo,
          size: const Size(320, 700),
          scale: scale,
        );
        expect(tester.takeException(), isNull);
        expect(_illustration(tester), const Size(104, 104));
        expect(
          find.textContaining('a.very.long.address@example-clinic.com'),
          findsOneWidget,
        );
        for (final text in ['Open my email app', 'Resend email', 'Sign out']) {
          await tester.ensureVisible(find.text(text));
          await tester.pump();
          final r = tester.getRect(find.text(text));
          expect(r.left, greaterThanOrEqualTo(0));
          expect(r.right, lessThanOrEqualTo(320));
          expect(r.bottom, lessThanOrEqualTo(700));
        }
        await tester.tap(find.text('Sign out'));
        await tester.pump();
        expect(repo.signOuts, 1);
      });
    }

    testWidgets('exactly 720 px tall is not compact', (tester) async {
      await _pump(tester, size: const Size(393, 720));
      expect(_illustration(tester), const Size(128, 128));
    });

    testWidgets('no signed-in email falls back to "you"', (tester) async {
      await _pump(tester, repo: _Repo(email: null));
      expect(
        find.text(
          'Open the link in the email we sent to you. '
          'This page continues on its own.',
        ),
        findsOneWidget,
      );
    });
  });

  group('Open my email app', () {
    testWidgets('a non-platform error shows the notice, once, on repeated '
        'taps', (tester) async {
      final opener = _Opener(() async => throw StateError('boom'));
      await _pump(tester, opener: opener);

      await tester.tap(find.text('Open my email app'));
      await tester.pump();
      await tester.tap(find.text('Open my email app'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull);
      expect(opener.opens, 2);
      expect(find.text(_notice), findsOneWidget);
      expect(find.byKey(const Key('app-notice-error')), findsOneWidget);
    });

    testWidgets('a later success clears the notice', (tester) async {
      var ok = false;
      await _pump(tester, opener: _Opener(() async => ok));
      await tester.tap(find.text('Open my email app'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(_notice), findsOneWidget);

      ok = true;
      await tester.tap(find.text('Open my email app'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(_notice), findsNothing);
    });
  });

  group('ELE-130 behaviour unchanged', () {
    testWidgets('a periodic check finds the email verified: onVerified once, '
        'then checks stop', (tester) async {
      final repo = _Repo();
      var calls = 0;
      await _pump(tester, repo: repo, onVerified: () => calls++);

      await tester.pump(VerifyEmailScreen.checkInterval);
      expect(repo.checks, 1);
      expect(calls, 0);

      repo.verified = true;
      await tester.pump(VerifyEmailScreen.checkInterval);
      expect(calls, 1);
      final checks = repo.checks;
      await tester.pump(VerifyEmailScreen.checkInterval * 3);
      expect(repo.checks, checks);
      expect(calls, 1);
    });

    testWidgets('a resume checks at once', (tester) async {
      final repo = _Repo()..verified = true;
      var calls = 0;
      await _pump(tester, repo: repo, onVerified: () => calls++);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(calls, 1);
    });
  });
}

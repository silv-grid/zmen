import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/services/email_app_opener.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/repositories/auth_repository.dart';
import 'package:zmen_mobile/features/auth/presentation/verify_email_screen.dart';

import 'helpers/bundled_fonts.dart';

/// ELE-135: the centred Verify Email layout from ui/others/Verify Email.png
/// with an "Open my email app" button.
class _FakeUser extends Fake implements User {
  @override
  bool get emailVerified => false;
  @override
  String? get email => 'ada@example.com';
}

class _FakeAuthRepository extends AuthRepository {
  User? user = _FakeUser();
  int resends = 0;
  int signOuts = 0;

  @override
  User? get currentUser => user;
  @override
  Future<bool> reloadAndCheckVerified() async => false;
  @override
  Future<void> resendVerificationEmail() async => resends++;
  @override
  Future<void> signOut() async => signOuts++;
}

class _FakeOpener implements EmailAppOpener {
  _FakeOpener({this.result = true, this.error});

  final bool result;
  final Object? error;
  int opens = 0;

  @override
  Future<bool> open() async {
    opens++;
    if (error != null) throw error!;
    return result;
  }
}

Future<void> _pump(
  WidgetTester tester, {
  _FakeAuthRepository? repo,
  EmailAppOpener? opener,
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
        auth: repo ?? _FakeAuthRepository(),
        emailApp: opener ?? _FakeOpener(),
      ),
    ),
  );
  await tester.pump();
}

const _noEmailApp = 'No email app found. Open your email in a browser.';

void main() {
  setUpAll(loadBundledFonts);

  group('content', () {
    testWidgets('title, body with the address, hint and actions', (
      tester,
    ) async {
      await _pump(tester);

      expect(find.text('Verify your email'), findsOneWidget);
      expect(
        find.text(
          'Open the link in the email we sent to ada@example.com. '
          'This page continues on its own.',
        ),
        findsOneWidget,
      );
      expect(find.text('Waiting for verification'), findsOneWidget);
      expect(find.text('Open my email app'), findsOneWidget);
      expect(find.text('Resend email'), findsOneWidget);
      expect(find.text('Use a different email?'), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);
    });

    testWidgets('the illustration is one "Email sent" label', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);

      expect(find.bySemanticsLabel('Email sent'), findsOneWidget);
      // The badge digit is not read on its own.
      expect(find.bySemanticsLabel('1'), findsNothing);
      handle.dispose();
    });
  });

  group('layout', () {
    testWidgets('title, body, hint and buttons are centred', (tester) async {
      await _pump(tester);
      const centre = 393 / 2;

      for (final finder in [
        find.byKey(const Key('verify-email-illustration')),
        find.text('Verify your email'),
        // The hint row: spinner and text together.
        find
            .ancestor(
              of: find.text('Waiting for verification'),
              matching: find.byType(Row),
            )
            .first,
        find.widgetWithText(PrimaryButton, 'Open my email app'),
        find.text('Resend email'),
      ]) {
        expect(
          tester.getCenter(finder).dx,
          moreOrLessEquals(centre, epsilon: 12),
          reason: '$finder',
        );
      }
      final body = tester.widget<Text>(
        find.textContaining('This page continues on its own.'),
      );
      expect(body.textAlign, TextAlign.center);
    });

    testWidgets('the illustration sits in the upper third', (tester) async {
      await _pump(tester);

      final art = tester.getRect(
        find.byKey(const Key('verify-email-illustration')),
      );
      expect(art.width, moreOrLessEquals(128, epsilon: 4));
      expect(art.center.dy, lessThan(852 / 3));
    });

    testWidgets('the main button is full width and the Resend link sits '
        'below it', (tester) async {
      await _pump(tester);

      final button = tester.getRect(
        find.widgetWithText(PrimaryButton, 'Open my email app'),
      );
      expect(button.width, moreOrLessEquals(393 - 2 * 20, epsilon: 1));
      expect(
        tester.getRect(find.text('Resend email')).top,
        greaterThan(button.bottom),
      );
    });

    testWidgets('Sign out sits at the bottom when there is room', (
      tester,
    ) async {
      await _pump(tester);

      final signOut = tester.getRect(find.text('Sign out'));
      expect(signOut.bottom, greaterThan(852 - 80));
    });

    for (final size in const [Size(393, 852), Size(320, 700)]) {
      for (final scale in const [1.0, 1.5, 2.0]) {
        testWidgets('fits at ${size.width.toInt()}x${size.height.toInt()} '
            'x$scale and every action can be reached', (tester) async {
          final repo = _FakeAuthRepository();
          await _pump(tester, repo: repo, size: size, scale: scale);
          expect(tester.takeException(), isNull);

          await tester.ensureVisible(find.text('Sign out'));
          await tester.pump();
          await tester.tap(find.text('Sign out'));
          await tester.pump();
          expect(repo.signOuts, 1);
        });
      }
    }
  });

  group('open my email app', () {
    testWidgets('opens the email app with no notice', (tester) async {
      final opener = _FakeOpener();
      await _pump(tester, opener: opener);

      await tester.tap(find.text('Open my email app'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(opener.opens, 1);
      expect(find.text(_noEmailApp), findsNothing);
    });

    testWidgets('no email app shows the notice', (tester) async {
      final opener = _FakeOpener(result: false);
      await _pump(tester, opener: opener);

      await tester.tap(find.text('Open my email app'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(opener.opens, 1);
      expect(find.text(_noEmailApp), findsOneWidget);
    });

    testWidgets('an error shows the same notice', (tester) async {
      final opener = _FakeOpener(error: PlatformException(code: 'boom'));
      await _pump(tester, opener: opener);

      await tester.tap(find.text('Open my email app'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull);
      expect(find.text(_noEmailApp), findsOneWidget);
    });
  });

  group('resend and sign out', () {
    testWidgets('Resend sends and shows the sent notice', (tester) async {
      final repo = _FakeAuthRepository();
      await _pump(tester, repo: repo);

      await tester.tap(find.text('Resend email'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(repo.resends, 1);
      expect(find.text('Verification email sent.'), findsOneWidget);
    });

    testWidgets('Resend is a primary text button with a 48 px tap area', (
      tester,
    ) async {
      await _pump(tester);

      final label = tester.widget<Text>(find.text('Resend email'));
      final style = DefaultTextStyle.of(
        tester.element(find.text('Resend email')),
      ).style.merge(label.style);
      expect(style.color, AppColors.primary);
      expect(
        tester.getSize(find.widgetWithText(TextButton, 'Resend email')).height,
        greaterThanOrEqualTo(48),
      );
    });

    testWidgets('Sign out signs out', (tester) async {
      final repo = _FakeAuthRepository();
      await _pump(tester, repo: repo);

      await tester.tap(find.text('Sign out'));
      await tester.pump();

      expect(repo.signOuts, 1);
    });
  });

  group('MethodChannelEmailAppOpener', () {
    const channel = MethodChannelEmailAppOpener.channel;

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    void mock(Future<Object?>? Function(MethodCall call) handler) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, handler);
    }

    test('calls openEmailApp and returns its result', () async {
      final calls = <String>[];
      mock((call) async {
        calls.add(call.method);
        return true;
      });
      expect(await const MethodChannelEmailAppOpener().open(), isTrue);
      expect(calls, ['openEmailApp']);
    });

    test('false from the platform is false', () async {
      mock((_) async => false);
      expect(await const MethodChannelEmailAppOpener().open(), isFalse);
    });

    test('a platform error is false', () async {
      mock((_) async => throw PlatformException(code: 'x'));
      expect(await const MethodChannelEmailAppOpener().open(), isFalse);
    });

    test('no platform side is false', () async {
      expect(await const MethodChannelEmailAppOpener().open(), isFalse);
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/features/auth/presentation/login_page.dart';
import 'package:zmen_mobile/features/auth/presentation/signup_page.dart';
import 'package:zmen_mobile/features/auth/presentation/verify_email_screen.dart';

/// ELE-107: request failures on the auth screens are compact floating
/// notices; the password checks are field validation under their fields.
Future<void> _pump(WidgetTester tester, Widget page) async {
  await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: page));
  await tester.pump();
}

/// Lets the notice finish its entrance animation.
Future<void> _showNotice(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 800));
}

Finder get _errorNotice => find.byKey(const Key('app-notice-error'));

void _expectErrorNotice(WidgetTester tester, String text) {
  expect(_errorNotice, findsOneWidget);
  expect(
    find.descendant(of: _errorNotice, matching: find.text(text)),
    findsOneWidget,
  );
  expect(
    tester.widget<SnackBar>(_errorNotice).backgroundColor,
    AppTheme.light.colorScheme.errorContainer,
  );
  expect(find.byType(InfoNote), findsNothing);
}

void main() {
  testWidgets('login shows a failed sign-in as a notice and keeps the fields', (
    tester,
  ) async {
    await _pump(tester, const LoginPage());
    await tester.enterText(find.byType(TextField).at(0), 'a@b.co');
    await tester.enterText(find.byType(TextField).at(1), 'secret1');

    await tester.tap(find.text('Log In'));
    await tester.pump();
    await _showNotice(tester);

    expect(_errorNotice, findsOneWidget);
    expect(find.byType(InfoNote), findsNothing);
    expect(find.text('a@b.co'), findsOneWidget);
    // The button is usable again for a retry.
    expect(
      tester.widget<PrimaryButton>(find.byType(PrimaryButton).first).onPressed,
      isNotNull,
    );
    // A second failed attempt replaces rather than stacks.
    await tester.tap(find.text('Log In'));
    await tester.pump();
    await _showNotice(tester);
    expect(_errorNotice, findsOneWidget);
  });

  testWidgets('signup puts a password mismatch under the confirm field', (
    tester,
  ) async {
    await _pump(tester, const SignUpPage());

    await tester.enterText(find.byType(TextField).at(2), 'secret1');
    await tester.enterText(find.byType(TextField).at(3), 'secret2');
    await tester.tap(find.text('Sign Up'));
    await tester.pump();

    expect(find.text('Passwords do not match.'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(InfoNote), findsNothing);

    // Fixing it clears the message.
    await tester.enterText(find.byType(TextField).at(3), 'secret1');
    await tester.pump();
    expect(find.text('Passwords do not match.'), findsNothing);
  });

  testWidgets('signup puts a short password under the password field', (
    tester,
  ) async {
    await _pump(tester, const SignUpPage());

    await tester.enterText(find.byType(TextField).at(2), 'abc');
    await tester.enterText(find.byType(TextField).at(3), 'abc');
    await tester.tap(find.text('Sign Up'));
    await tester.pump();

    expect(
      find.text('Password must be at least 6 characters.'),
      findsOneWidget,
    );
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a failed sign-up request is a notice and keeps the fields', (
    tester,
  ) async {
    await _pump(tester, const SignUpPage());
    await tester.enterText(find.byType(TextField).at(0), 'ada');
    await tester.enterText(find.byType(TextField).at(2), 'secret1');
    await tester.enterText(find.byType(TextField).at(3), 'secret1');

    await tester.tap(find.text('Sign Up'));
    await tester.pump();
    await _showNotice(tester);

    expect(_errorNotice, findsOneWidget);
    expect(find.text('ada'), findsOneWidget);
    expect(find.text('Passwords do not match.'), findsNothing);
  });

  testWidgets('verify email shows "not verified yet" as a notice', (
    tester,
  ) async {
    await _pump(tester, const VerifyEmailScreen());

    await tester.tap(find.text("I've verified"));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await _showNotice(tester);

    _expectErrorNotice(tester, 'Not verified yet — check your inbox.');
  });
}

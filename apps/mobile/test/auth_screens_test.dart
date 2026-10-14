import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/features/auth/presentation/login_page.dart';
import 'package:zmen_mobile/features/auth/presentation/signup_page.dart';
import 'package:zmen_mobile/features/auth/presentation/verify_email_screen.dart';

/// ELE-42: inline errors on the auth screens render as the error `InfoNote`
/// (same text as before, error colors, announced as a live region).
Future<void> _pump(WidgetTester tester, Widget page) async {
  await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: page));
  await tester.pump();
}

void _expectErrorNote(WidgetTester tester, String text) {
  final note = find.widgetWithText(InfoNote, text);
  expect(note, findsOneWidget);

  final box = tester.widget<DecoratedBox>(
    find.descendant(of: note, matching: find.byType(DecoratedBox)).first,
  );
  expect(
    (box.decoration as BoxDecoration).color,
    AppTheme.light.colorScheme.errorContainer,
  );
  expect(
    tester
        .widget<Icon>(find.descendant(of: note, matching: find.byType(Icon)))
        .color,
    AppTheme.light.colorScheme.error,
  );
  expect(
    tester
        .getSemantics(find.descendant(of: note, matching: find.text(text)))
        .getSemanticsData()
        .flagsCollection
        .isLiveRegion,
    isTrue,
  );
}

void main() {
  testWidgets('login shows a failed sign-in as an error note', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const LoginPage());

    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();

    final error = tester.widget<InfoNote>(find.byType(InfoNote)).text!;
    expect(error, isNotEmpty);
    _expectErrorNote(tester, error);
    handle.dispose();
  });

  testWidgets('signup shows a password mismatch as an error note', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const SignUpPage());

    await tester.enterText(find.byType(TextField).at(2), 'secret1');
    await tester.enterText(find.byType(TextField).at(3), 'secret2');
    await tester.tap(find.text('Sign Up'));
    await tester.pump();

    _expectErrorNote(tester, 'Passwords do not match.');
    handle.dispose();
  });

  testWidgets('verify email shows "not verified yet" as an error note', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const VerifyEmailScreen());

    await tester.tap(find.text("I've verified"));
    await tester.pumpAndSettle();

    _expectErrorNote(tester, 'Not verified yet — check your inbox.');
    handle.dispose();
  });
}

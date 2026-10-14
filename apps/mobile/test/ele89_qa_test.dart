import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/features/auth/presentation/login_page.dart';

/// ELE-89 QA: the debug-only "Preview UI" block is gone from Login and the
/// rest of the screen is intact. Tests run in debug mode, so a re-added
/// `kDebugMode` block would show up here.
void main() {
  Future<void> pumpLogin(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const LoginPage()),
    );
    await tester.pump();
  }

  testWidgets('no preview or skip text anywhere on Login', (tester) async {
    await pumpLogin(tester);
    expect(find.textContaining('Preview', findRichText: true), findsNothing);
    expect(find.textContaining('skip', findRichText: true), findsNothing);
    expect(find.textContaining('Skip', findRichText: true), findsNothing);
  });

  testWidgets('no debug caption or Firebase-not-connected label', (
    tester,
  ) async {
    await pumpLogin(tester);
    expect(find.textContaining('DEBUG', findRichText: true), findsNothing);
    expect(find.textContaining('not connected', findRichText: true),
        findsNothing);
  });

  testWidgets('no Divider and no tonal button on Login', (tester) async {
    await pumpLogin(tester);
    expect(find.byType(Divider), findsNothing);
    expect(find.byType(TonalButton), findsNothing);
  });

  testWidgets('both fields, Log In and Sign Up are still present', (
    tester,
  ) async {
    await pumpLogin(tester);
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('Email Address'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
    expect(find.text('Sign Up'), findsOneWidget);
    expect(find.text('Do not have an account yet?'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/features/auth/presentation/login_page.dart';

/// ELE-89: Login has no "Preview UI (skip sign-in)" button and no debug label.
/// Tests run in debug mode, so this fails if the kDebugMode block comes back.
void main() {
  testWidgets('login shows no preview button and no debug label', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const LoginPage()),
    );
    await tester.pump();

    expect(find.text('Preview UI (skip sign-in)'), findsNothing);
    expect(find.textContaining('DEBUG ONLY'), findsNothing);
  });
}

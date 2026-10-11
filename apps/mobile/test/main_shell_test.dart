import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/main_shell.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';
import 'package:zmen_mobile/features/test/presentation/start_test_page.dart';

Widget _host() => MaterialApp(theme: AppTheme.light, home: const MainShell());

void main() {
  group('MainShell navigation', () {
    testWidgets('shows the five FlutterFlow destinations in order', (
      tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pump();

      for (final label in ['Home', 'History', 'Test', 'Maps', 'Settings']) {
        expect(
          find.text(label),
          findsWidgets,
          reason: '$label is missing from the navigation bar',
        );
      }
    });

    testWidgets('opens Home first', (tester) async {
      await tester.pumpWidget(_host());
      await tester.pump();

      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('switches to History without losing the shell', (tester) async {
      await tester.pumpWidget(_host());
      await tester.pump();

      await tester.tap(find.text('History').last);
      await tester.pumpAndSettle();

      expect(find.byType(HistoryPage), findsOneWidget);
      // The bar itself must survive the switch.
      expect(find.text('Settings'), findsWidgets);
    });

    testWidgets('Settings reaches Account Settings', (tester) async {
      await tester.pumpWidget(_host());
      await tester.pump();

      await tester.tap(find.text('Settings').last);
      await tester.pumpAndSettle();

      expect(find.byType(AccountSettingsPage), findsOneWidget);
    });

    testWidgets('Test is an action that pushes over the shell, not a tab', (
      tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pump();

      await tester.tap(find.text('Test').last);
      await tester.pumpAndSettle();

      expect(find.byType(StartTestPage), findsOneWidget);
      // Pushed full-screen: the navigation bar must not be visible during a
      // test, so a stray tab tap cannot abandon it half-finished.
      expect(find.text('Maps'), findsNothing);
    });

    testWidgets('Consult a Doctor on Home switches to the Care tab', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 1500);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host());
      await tester.pump();

      await tester.tap(find.text('Consult a Doctor'));
      await tester.pump();
      await tester.pump();

      expect(find.byType(FindHospitalPage), findsOneWidget);
      // The bar is still there: it is a tab switch, not a pushed page.
      expect(find.text('Settings'), findsWidgets);
    });
  });
}

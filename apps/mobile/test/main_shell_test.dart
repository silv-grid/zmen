import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/main_shell.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'helpers/fake_app_services.dart';
import 'package:zmen_mobile/features/doctor/presentation/call_doctor_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';
import 'package:zmen_mobile/features/test/presentation/start_test_page.dart';

Widget _host() => MaterialApp(
  theme: AppTheme.light,
  builder: fakeServicesBuilder,
  home: const MainShell(),
);

void main() {
  group('MainShell navigation', () {
    testWidgets('shows Home, History, the Test FAB, Care and Settings', (
      tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pump();

      for (final label in ['Home', 'History', 'Care', 'Settings']) {
        expect(
          find.text(label),
          findsWidgets,
          reason: '$label is missing from the navigation bar',
        );
      }
      expect(find.bySemanticsLabel('Start a test'), findsOneWidget);
      expect(find.text('Maps'), findsNothing);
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

      await tester.tap(find.bySemanticsLabel('Start a test'));
      await tester.pumpAndSettle();

      expect(find.byType(StartTestPage), findsOneWidget);
      // Pushed full-screen: the navigation bar must not be visible during a
      // test, so a stray tab tap cannot abandon it half-finished.
      expect(find.text('Care'), findsNothing);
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

      expect(find.byType(CallDoctorPage), findsOneWidget);
      // The bar is still there: it is a tab switch, not a pushed page.
      expect(find.text('Settings'), findsWidgets);
    });

    testWidgets('Care opens CallDoctorPage, and only on first visit', (
      tester,
    ) async {
      await tester.pumpWidget(_host());
      await tester.pump();

      // Lazy mount: nothing in Care (and so no location request) exists at
      // sign-in. MainShell does not take a LocationService, so the call count
      // cannot be observed without an interface change; the page not being
      // built is the proof.
      expect(find.byType(CallDoctorPage), findsNothing);
      expect(find.byType(FindHospitalPage), findsNothing);

      await tester.tap(find.text('Care'));
      await tester.pump();
      await tester.pump();

      expect(find.byType(CallDoctorPage), findsOneWidget);
      expect(find.byType(FindHospitalPage), findsNothing);
    });

    testWidgets('Care at the tab root has no back arrow', (tester) async {
      await tester.pumpWidget(_host());
      await tester.pump();

      await tester.tap(find.text('Care'));
      await tester.pump();
      await tester.pump();

      expect(find.byTooltip('Back'), findsNothing);
    });

    testWidgets('each tab keeps its own back stack', (tester) async {
      tester.view.physicalSize = const Size(393, 1500);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host());
      await tester.pump();

      await tester.tap(find.text('Care'));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byKey(const Key('hospital-row')));
      await tester.pump();
      await tester.pump();
      expect(find.byType(FindHospitalPage), findsOneWidget);
      expect(
        tester
            .widget<FindHospitalPage>(find.byType(FindHospitalPage))
            .screeningContext,
        isNull,
      );
      expect(
        tester
            .widget<CallDoctorPage>(
              find.byType(CallDoctorPage, skipOffstage: false),
            )
            .screeningContext,
        isNull,
      );

      await tester.tap(find.text('History'));
      await tester.pump();
      await tester.tap(find.text('Care'));
      await tester.pump();
      // Switching away and back must not reset the pushed page. Offstage
      // tabs stay mounted, so check it is the visible one.
      expect(find.byType(FindHospitalPage), findsOneWidget);

      // Tapping the active tab pops it to the root.
      await tester.tap(find.text('Care'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(FindHospitalPage), findsNothing);
      expect(find.byType(CallDoctorPage), findsOneWidget);
    });
  });
}

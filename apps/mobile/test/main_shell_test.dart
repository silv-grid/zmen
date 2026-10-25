import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/main_shell.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'helpers/fake_app_services.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/presentation/facility_skeletons.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';
import 'package:zmen_mobile/features/test/presentation/start_test_page.dart';

Widget _host({
  FakeFacilityRepository? repository,
  FakeLocationService? location,
}) => MaterialApp(
  theme: AppTheme.light,
  builder: (_, child) => withFakeServices(
    child ?? const SizedBox.shrink(),
    repository: repository,
    location: location,
  ),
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

      expect(find.byType(FindHospitalPage), findsOneWidget);
      // The bar is still there: it is a tab switch, not a pushed page.
      expect(find.text('Settings'), findsWidgets);
    });

    testWidgets('Care is Find a Hospital itself, and only on first visit', (
      tester,
    ) async {
      final repository = FakeFacilityRepository();
      final location = FakeLocationService();
      await tester.pumpWidget(
        _host(repository: repository, location: location),
      );
      await tester.pump();

      // Lazy mount: nothing in Care (and so no location request) exists at
      // sign-in.
      expect(find.byType(FindHospitalPage), findsNothing);
      expect(repository.callCount, 0);

      await tester.tap(find.text('Care'));
      await tester.pump();
      await tester.pump();

      expect(find.byType(FindHospitalPage), findsOneWidget);
      expect(find.text('Find A Hospital'), findsOneWidget);
      expect(
        tester
            .widget<FindHospitalPage>(find.byType(FindHospitalPage))
            .screeningContext,
        isNull,
      );
    });

    testWidgets('Care at the tab root has no back arrow', (tester) async {
      await tester.pumpWidget(_host());
      await tester.pump();

      await tester.tap(find.text('Care'));
      await tester.pump();
      await tester.pump();

      expect(find.byTooltip('Back'), findsNothing);
    });

    testWidgets('leaving Care and coming back makes no new facility call', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 1500);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final repository = FakeFacilityRepository();
      final location = FakeLocationService();
      await tester.pumpWidget(
        _host(repository: repository, location: location),
      );
      await tester.pump();

      await tester.tap(find.text('Care'));
      await tester.pumpAndSettle();
      expect(repository.callCount, 1);
      final requests = location.requestCount;
      expect(find.text('Sample General Hospital'), findsWidgets);

      await tester.tap(find.text('History').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Care').last);
      await tester.pump();

      // Results are on screen at once: no shimmer, no new fetch.
      expect(find.byType(FacilityListSkeleton), findsNothing);
      expect(find.byType(FindHospitalSkeleton), findsNothing);
      expect(find.text('Sample General Hospital'), findsWidgets);
      await tester.pumpAndSettle();
      expect(repository.callCount, 1);
      expect(location.requestCount, requests);
    });

    testWidgets('the filter survives a tab switch', (tester) async {
      tester.view.physicalSize = const Size(393, 1500);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host());
      await tester.pump();

      await tester.tap(find.text('Care'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Urology'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Home').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Care').last);
      await tester.pumpAndSettle();

      final chip = tester.widget<AppChip>(
        find.widgetWithText(AppChip, 'Urology'),
      );
      expect(chip.selected, isTrue);
    });
  });
}

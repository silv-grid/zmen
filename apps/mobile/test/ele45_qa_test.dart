import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/main_shell.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';

import 'helpers/fake_app_services.dart';

/// ELE-45 QA additions. Kept apart from main_shell_test.dart so Frontend's own
/// tests are not edited. They close the gaps found while mutating the shell.

Widget _host() => MaterialApp(
  theme: AppTheme.light,
  builder: fakeServicesBuilder,
  home: const MainShell(),
);

Finder _inBar(String label) => find.descendant(
  of: find.byKey(const ValueKey('bottom-nav-bar')),
  matching: find.text(label),
);

Future<void> _pumpShell(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 1500);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_host());
  await tester.pump();
}

Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(_inBar(label));
  await tester.pump();
  await tester.pump();
}

void main() {
  group('MainShell lazy mounting (offstage tabs included)', () {
    // The default finder skips offstage widgets, and IndexedStack keeps hidden
    // tabs built, so an eager mount is invisible without skipOffstage: false.
    testWidgets('only Home is built at start', (tester) async {
      await _pumpShell(tester);

      expect(find.byType(HomePage, skipOffstage: false), findsOneWidget);
      expect(find.byType(HistoryPage, skipOffstage: false), findsNothing);
      expect(find.byType(FindHospitalPage, skipOffstage: false), findsNothing);
      expect(
        find.byType(AccountSettingsPage, skipOffstage: false),
        findsNothing,
      );
    });

    testWidgets('a tab is built on its first visit and no other is', (
      tester,
    ) async {
      await _pumpShell(tester);

      await _tapTab(tester, 'History');
      expect(find.byType(HistoryPage, skipOffstage: false), findsOneWidget);
      expect(find.byType(FindHospitalPage, skipOffstage: false), findsNothing);
      expect(
        find.byType(AccountSettingsPage, skipOffstage: false),
        findsNothing,
      );

      await _tapTab(tester, 'Care');
      expect(
        find.byType(FindHospitalPage, skipOffstage: false),
        findsOneWidget,
      );
      expect(
        find.byType(AccountSettingsPage, skipOffstage: false),
        findsNothing,
      );
    });
  });

  group('MainShell back stacks', () {
    testWidgets('tapping the active Settings tab pops it to the root', (
      tester,
    ) async {
      await _pumpShell(tester);

      await _tapTab(tester, 'Settings');
      await tester.tap(find.text('Find a Hospital & Clinics'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(FindHospitalPage), findsOneWidget);

      await _tapTab(tester, 'Settings');
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(FindHospitalPage), findsNothing);
      expect(find.byType(AccountSettingsPage), findsOneWidget);
    });

    testWidgets('a page pushed in Settings survives a trip to Care', (
      tester,
    ) async {
      await _pumpShell(tester);

      await _tapTab(tester, 'Settings');
      await tester.tap(find.text('Find a Hospital & Clinics'));
      await tester.pump();
      await tester.pump();

      // Care is Find a Hospital itself now, so one page is visible in each
      // tab; the other tab's copy is offstage.
      await _tapTab(tester, 'Care');
      expect(find.byType(FindHospitalPage), findsOneWidget);
      expect(
        find.byType(FindHospitalPage, skipOffstage: false),
        findsNWidgets(2),
      );
      await _tapTab(tester, 'Settings');
      expect(find.byType(FindHospitalPage), findsOneWidget);
    });

    testWidgets('system back pops the pushed page in the active tab only', (
      tester,
    ) async {
      await _pumpShell(tester);

      await _tapTab(tester, 'Settings');
      await tester.tap(find.text('Find a Hospital & Clinics'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(FindHospitalPage), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(FindHospitalPage), findsNothing);
      expect(find.byType(AccountSettingsPage), findsOneWidget);
    });

    testWidgets('system back from a tab root returns to Home', (tester) async {
      await _pumpShell(tester);

      await _tapTab(tester, 'Care');
      expect(find.byType(HomePage), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(FindHospitalPage), findsNothing);
    });
  });

  group('BottomNav in the shell', () {
    testWidgets('the four tabs and the FAB are at least 48 dp to tap', (
      tester,
    ) async {
      await _pumpShell(tester);

      for (final label in ['Home', 'History', 'Care', 'Settings']) {
        final size = tester.getSize(
          find
              .ancestor(of: _inBar(label), matching: find.byType(InkWell))
              .first,
        );
        expect(size.width, greaterThanOrEqualTo(48), reason: label);
        expect(size.height, greaterThanOrEqualTo(48), reason: label);
      }
      final fab = tester.getSize(find.byKey(const ValueKey('bottom-nav-fab')));
      expect(fab.width, greaterThanOrEqualTo(48));
      expect(fab.height, greaterThanOrEqualTo(48));
    });

    testWidgets('the Care tab uses the medical_services icon', (tester) async {
      await _pumpShell(tester);

      final bar = find.byKey(const ValueKey('bottom-nav-bar'));
      expect(
        find.descendant(
          of: bar,
          matching: find.byIcon(Icons.medical_services_outlined),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: bar, matching: find.byIcon(Icons.map_outlined)),
        findsNothing,
      );
    });

    testWidgets('the FAB flask icon is 22 dp in a 48 dp circle', (
      tester,
    ) async {
      await _pumpShell(tester);

      final icon = tester.widget<Icon>(
        find.descendant(
          of: find.byKey(const ValueKey('bottom-nav-fab')),
          matching: find.byIcon(Icons.science_outlined),
        ),
      );
      expect(icon.size, 22);
      expect(
        tester.getSize(find.byKey(const ValueKey('bottom-nav-fab'))),
        const Size(48, 48),
      );
    });

    testWidgets('the FAB rises 3 dp above the bar (ui/main/Home.png)', (
      tester,
    ) async {
      await _pumpShell(tester);

      final barTop = tester
          .getTopLeft(find.byKey(const ValueKey('bottom-nav-bar')))
          .dy;
      final fabTop = tester
          .getTopLeft(find.byKey(const ValueKey('bottom-nav-fab')))
          .dy;
      expect(barTop - fabTop, closeTo(3, 0.5));
    });
  });
}

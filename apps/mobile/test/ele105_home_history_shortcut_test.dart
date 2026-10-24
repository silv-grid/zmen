import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/main_shell.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/bottom_nav.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/history/presentation/history_detail_page.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';

import 'helpers/fake_app_services.dart';

final _entries = [
  HistoryEntry(
    id: 'a',
    title: 'Assessment',
    result: 'Normal',
    resultBadge: 'normal',
    sourceId: 'a',
    createdAt: DateTime.now().subtract(const Duration(days: 2)),
    phLevel: 7.4,
    spermConcentration: 34,
  ),
];

Future<void> _pumpShell(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 1500);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => withFakeServices(
        child ?? const SizedBox.shrink(),
        assessments: FakeProAssessmentRepository(history: _entries),
      ),
      home: const MainShell(),
    ),
  );
  await tester.pump();
  await tester.pump();
}

int _selectedTab(WidgetTester tester) =>
    tester.widget<BottomNav>(find.byType(BottomNav)).currentIndex;

Future<void> _viewAll(WidgetTester tester) async {
  await tester.tap(find.text('View all'));
  await tester.pumpAndSettle();
}

Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(BottomNav), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('ELE-105 Home History shortcut switches tabs', () {
    testWidgets('View all selects the History tab in the nav bar', (
      tester,
    ) async {
      await _pumpShell(tester);
      expect(_selectedTab(tester), 0);
      await _viewAll(tester);
      expect(_selectedTab(tester), 1);
      expect(find.byType(HistoryPage), findsOneWidget);
    });

    testWidgets('switching back to Home shows Home, not History', (
      tester,
    ) async {
      await _pumpShell(tester);
      await _viewAll(tester);
      // The reported repro: leave to another tab, then come back to Home.
      await _tapTab(tester, 'Settings');
      await _tapTab(tester, 'Home');
      expect(_selectedTab(tester), 0);
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(HistoryPage), findsNothing);
    });

    testWidgets('repeated use never stacks History routes', (tester) async {
      await _pumpShell(tester);
      for (var i = 0; i < 3; i++) {
        await _viewAll(tester);
        await _tapTab(tester, 'Settings');
        await _tapTab(tester, 'Home');
      }
      // One History page in the whole tree, including the offstage tab.
      expect(find.byType(HistoryPage, skipOffstage: false), findsOneWidget);
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('report detail and back stay correct after the shortcut', (
      tester,
    ) async {
      await _pumpShell(tester);
      await _viewAll(tester);
      await tester.tap(find.text('View report').first);
      await tester.pumpAndSettle();
      expect(find.byType(HistoryDetailPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(HistoryDetailPage), findsNothing);
      expect(find.byType(HistoryPage), findsOneWidget);
      expect(_selectedTab(tester), 1);
    });

    testWidgets('system back from the History tab returns to Home', (
      tester,
    ) async {
      await _pumpShell(tester);
      await _viewAll(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_selectedTab(tester), 0);
      expect(find.byType(HomePage), findsOneWidget);
    });
  });

  group('ELE-105 Home avatar switches to the Settings tab', () {
    testWidgets('the avatar selects Settings in the nav bar', (tester) async {
      await _pumpShell(tester);
      await tester.tap(find.byKey(const Key('home-avatar')));
      await tester.pumpAndSettle();
      expect(_selectedTab(tester), 3);
      expect(find.byType(AccountSettingsPage), findsOneWidget);
    });

    testWidgets('leaving and returning to Home shows Home', (tester) async {
      await _pumpShell(tester);
      await tester.tap(find.byKey(const Key('home-avatar')));
      await tester.pumpAndSettle();
      await _tapTab(tester, 'History');
      await _tapTab(tester, 'Home');
      expect(_selectedTab(tester), 0);
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(AccountSettingsPage), findsNothing);
    });

    testWidgets('repeated use never stacks Account Settings routes', (
      tester,
    ) async {
      await _pumpShell(tester);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byKey(const Key('home-avatar')));
        await tester.pumpAndSettle();
        await _tapTab(tester, 'Home');
      }
      expect(
        find.byType(AccountSettingsPage, skipOffstage: false),
        findsOneWidget,
      );
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/main_shell.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/bottom_nav.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'package:zmen_mobile/features/history/presentation/history_detail_page.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';

import 'helpers/fake_app_services.dart';

/// ELE-105 QA: the Home "View all" shortcut and the avatar switch the bottom
/// nav tab; they never push a page inside the Home navigator.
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

int _tab(WidgetTester tester) =>
    tester.widget<BottomNav>(find.byType(BottomNav)).currentIndex;

Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(BottomNav), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

/// The Home tab's own navigator must stay at its root route.
bool _homeCanPop(WidgetTester tester) => Navigator.of(
  tester.element(find.byType(HomePage, skipOffstage: false)),
).canPop();

void main() {
  testWidgets('View all and the avatar leave the Home navigator at its root', (
    tester,
  ) async {
    await _pumpShell(tester);
    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();
    expect(_homeCanPop(tester), isFalse);
    await _tapTab(tester, 'Home');
    await tester.tap(find.byKey(const Key('home-avatar')));
    await tester.pumpAndSettle();
    expect(_homeCanPop(tester), isFalse);
  });

  testWidgets('two quick taps on View all select History once', (tester) async {
    await _pumpShell(tester);
    await tester.tap(find.text('View all'));
    await tester.tap(find.text('View all'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(_tab(tester), 1);
    expect(find.byType(HistoryPage, skipOffstage: false), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_tab(tester), 0);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(HistoryPage), findsNothing);
  });

  testWidgets('two quick taps on the avatar select Settings once', (
    tester,
  ) async {
    await _pumpShell(tester);
    await tester.tap(find.byKey(const Key('home-avatar')));
    await tester.tap(find.byKey(const Key('home-avatar')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(_tab(tester), 3);
    expect(
      find.byType(AccountSettingsPage, skipOffstage: false),
      findsOneWidget,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_tab(tester), 0);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('system back from Settings (opened by avatar) returns to Home', (
    tester,
  ) async {
    await _pumpShell(tester);
    await tester.tap(find.byKey(const Key('home-avatar')));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_tab(tester), 0);
    expect(find.byType(AccountSettingsPage), findsNothing);
  });

  testWidgets('report detail stays in the History tab across tab switches', (
    tester,
  ) async {
    await _pumpShell(tester);
    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View report').first);
    await tester.pumpAndSettle();
    expect(find.byType(HistoryDetailPage), findsOneWidget);
    // The detail does not leak into Home.
    await _tapTab(tester, 'Home');
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(HistoryDetailPage), findsNothing);
    // Back on History it is still open; back closes it, then back leaves.
    await _tapTab(tester, 'History');
    expect(find.byType(HistoryDetailPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HistoryPage), findsOneWidget);
    expect(_tab(tester), 1);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_tab(tester), 0);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('Consult a Doctor still selects the Care tab', (tester) async {
    await _pumpShell(tester);
    await tester.tap(find.text('Consult a Doctor'));
    await tester.pumpAndSettle();
    expect(_tab(tester), 2);
    expect(find.byType(FindHospitalPage), findsOneWidget);
  });

  testWidgets('without the callbacks the standalone Home taps are inert', (
    tester,
  ) async {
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
        home: const HomePage(),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('View all'), warnIfMissed: false);
    await tester.tap(find.byKey(const Key('home-avatar')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(HistoryPage), findsNothing);
    expect(find.byType(AccountSettingsPage), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

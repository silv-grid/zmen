import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/home/presentation/week_strip.dart';

import 'helpers/fake_app_services.dart';

/// QA checks for ELE-92 (swipeable Home week strip), beyond Frontend's own.

Future<void> _pump(
  WidgetTester tester,
  DateTime today,
  Set<DateTime> testDays, {
  double width = 393,
  double scale = 1.0,
}) async {
  tester.view.physicalSize = Size(width, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 852),
          textScaler: TextScaler.linear(scale),
        ),
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(AppSpacing.pageGutter),
            child: WeekStrip(today: today, testDays: testDays),
          ),
        ),
      ),
    ),
  );
}

Future<void> _back(WidgetTester tester) async {
  await tester.fling(find.byType(PageView), const Offset(300, 0), 1000);
  await tester.pumpAndSettle();
}

String _key(DateTime d) =>
    'day-${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

HistoryEntry _entry(String id, DateTime at) => HistoryEntry(
  id: id,
  title: 'Assessment',
  result: 'Normal',
  resultBadge: 'normal',
  sourceId: id,
  createdAt: at,
);

void main() {
  testWidgets('year boundary week is labelled across December and January', (
    tester,
  ) async {
    // Wed 6 Jan 2027. The previous Sunday-start week is Dec 27 - Jan 2.
    await _pump(tester, DateTime(2027, 1, 6, 9), {DateTime(2026, 12, 29)});
    expect(find.text('January 6'), findsOneWidget);
    await _back(tester);
    expect(find.text('Dec 27 - Jan 2'), findsOneWidget);
    expect(find.byKey(const Key('day-2026-12-27')), findsOneWidget);
    expect(find.byKey(const Key('day-2027-01-02')), findsOneWidget);
    expect(find.byKey(const Key('day-2027-01-03')), findsNothing);
  });

  testWidgets('every week stepped back starts on a Sunday and is contiguous', (
    tester,
  ) async {
    final today = DateTime(2026, 10, 14, 9);
    // 30 weeks back crosses a spring and an autumn clock change in most zones.
    final oldest = DateTime(2026, 3, 15);
    await _pump(tester, today, {oldest});
    var sunday = DateTime(2026, 10, 11);
    for (var n = 0; n < 30; n++) {
      await _back(tester);
      sunday = DateTime(sunday.year, sunday.month, sunday.day - 7);
      expect(sunday.weekday, DateTime.sunday);
      for (var i = 0; i < 7; i++) {
        final d = DateTime(sunday.year, sunday.month, sunday.day + i);
        expect(
          find.byKey(Key(_key(d))),
          findsOneWidget,
          reason: '$n ${_key(d)}',
        );
      }
    }
    // Oldest day's week (Sun 15 Mar) was reached and is the last page.
    expect(find.byKey(const Key('day-2026-03-15')), findsOneWidget);
    await _back(tester);
    expect(find.byKey(const Key('day-2026-03-15')), findsOneWidget);
    expect(find.byKey(const Key('day-2026-03-08')), findsNothing);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('no overflow on a past week at text scale $scale, 360 dp', (
      tester,
    ) async {
      await _pump(
        tester,
        DateTime(2026, 10, 14, 9),
        {DateTime(2026, 10, 1), DateTime(2026, 9, 22)},
        width: 360,
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 3; i++) {
        await _back(tester);
        expect(tester.takeException(), isNull);
      }
      expect(find.byKey(const Key('day-2026-09-22')), findsOneWidget);
    });
  }

  testWidgets('with no history there is one page and no scroll-right action', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, DateTime(2026, 10, 14, 9), {});
    final data = tester
        .getSemantics(find.bySemanticsLabel('This week'))
        .getSemanticsData();
    expect(data.hasAction(SemanticsAction.scrollRight), isFalse);
    expect(data.hasAction(SemanticsAction.scrollLeft), isFalse);
    await _back(tester);
    expect(find.text('October 14'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('label returns to today when swiping back to the current week', (
    tester,
  ) async {
    await _pump(tester, DateTime(2026, 10, 14, 9), {DateTime(2026, 9, 1)});
    await _back(tester);
    expect(find.text('Oct 4 - 10'), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('October 14'), findsOneWidget);
    expect(find.text('Oct 4 - 10'), findsNothing);
  });

  testWidgets(
    'Home: 60 legacy entries, metrics only for 8, strip reaches all',
    (tester) async {
      final asked = <String>[];
      // Daily entries from 13 Oct back 60 days: oldest is 15 Aug 2026.
      final entries = [
        for (var i = 0; i < 60; i++)
          _entry('e$i', DateTime(2026, 10, 13, 8).subtract(Duration(days: i))),
      ];
      tester.view.physicalSize = const Size(393, 1500);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: fakeServicesBuilder,
          home: HomePage(
            historyStream: () => Stream.value(entries),
            fillMetrics: (e) async {
              asked.add(e.id);
              return e;
            },
            userName: 'U',
            clock: () => DateTime(2026, 10, 14, 9),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(asked, [for (var i = 0; i < 8; i++) 'e$i']);
      for (var i = 0; i < 12; i++) {
        await tester.fling(find.byType(PageView), const Offset(300, 0), 1000);
        await tester.pumpAndSettle();
      }
      // Oldest entry 15 Aug 2026 (Sat): its week is Aug 9 - 15.
      expect(find.text('Aug 9 - 15'), findsOneWidget);
      expect(find.byKey(const Key('day-2026-08-15')), findsOneWidget);
      expect(find.byKey(const Key('day-2026-08-02')), findsNothing);
    },
  );
}

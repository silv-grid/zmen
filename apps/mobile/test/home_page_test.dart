import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/status_pill.dart';
import 'package:zmen_mobile/core/widgets/trend_chart.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';
import 'package:zmen_mobile/features/test/presentation/start_test_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/fake_app_services.dart';

/// Thursday 1 October 2026, morning: the day in `ui/main/Home.png`.
DateTime _clock() => DateTime(2026, 10, 1, 9);

HistoryEntry _entry(
  String id,
  DateTime at, {
  double? ph = 7.4,
  double? conc = 34,
}) => HistoryEntry(
  id: id,
  title: 'Assessment',
  result: 'Normal',
  resultBadge: 'normal',
  sourceId: id,
  createdAt: at,
  phLevel: ph,
  spermConcentration: conc,
);

final _entries = [
  _entry('c', DateTime(2026, 9, 27, 8), ph: 7.4, conc: 34),
  _entry('b', DateTime(2026, 9, 20, 8), ph: 8.1, conc: 28),
  _entry('a', DateTime(2026, 8, 4, 8), ph: 7.2, conc: 22),
];

Future<void> _pump(
  WidgetTester tester, {
  Stream<List<HistoryEntry>> Function()? stream,
  Future<HistoryEntry> Function(HistoryEntry)? fill,
  VoidCallback? onOpenCare,
  VoidCallback? onOpenHistory,
  VoidCallback? onOpenSettings,
  String? userName = 'Username',
}) async {
  tester.view.physicalSize = const Size(393, 1500);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: HomePage(
        historyStream: stream ?? () => Stream.value(_entries),
        fillMetrics: fill ?? (e) async => e,
        userName: userName,
        clock: _clock,
        onOpenCare: onOpenCare,
        onOpenHistory: onOpenHistory,
        onOpenSettings: onOpenSettings,
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

List<TrendChartPainter> _charts(WidgetTester tester) => [
  for (final w in tester.widgetList<CustomPaint>(
    find.descendant(
      of: find.byType(TrendChart),
      matching: find.byType(CustomPaint),
    ),
  ))
    w.painter! as TrendChartPainter,
];

Color? _circleColor(WidgetTester tester, String key) {
  final box = tester.widget<Container>(find.byKey(Key(key)));
  return (box.decoration as BoxDecoration?)?.color;
}

void main() {
  setUpAll(loadBundledFonts);

  group('header and calendar', () {
    testWidgets('greets by time of day with the user name', (tester) async {
      await _pump(tester);
      expect(find.text('Good Morning,'), findsOneWidget);
      expect(find.text('Username'), findsOneWidget);
    });

    testWidgets('falls back to "User" without a display name', (tester) async {
      await _pump(tester, userName: null);
      expect(find.text('User'), findsOneWidget);
    });

    testWidgets('shows today as month and day above the week strip', (
      tester,
    ) async {
      await _pump(tester);
      expect(find.text('October 1'), findsOneWidget);
      for (final n in ['27', '28', '29', '30', '1', '2', '3']) {
        expect(find.text(n), findsWidgets);
      }
      expect(find.text('TODAY'), findsOneWidget);
    });

    testWidgets('marks past test days, today, and plain days differently', (
      tester,
    ) async {
      await _pump(tester);
      final zmen = AppTheme.light.extension<ZmenColors>()!;
      // 27 Sep had a test.
      expect(_circleColor(tester, 'day-2026-09-27'), zmen.calendarPast);
      // Today is a filled primary circle even without a test.
      expect(_circleColor(tester, 'day-2026-10-01'), AppColors.primaryAction);
      // 28 Sep had no test.
      expect(_circleColor(tester, 'day-2026-09-28'), isNull);
    });
  });

  group('last check', () {
    testWidgets('counts days since the newest entry', (tester) async {
      await _pump(tester);
      expect(find.text('Last Check:'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('days ago'), findsOneWidget);
    });

    testWidgets('1 day reads "day ago"', (tester) async {
      await _pump(
        tester,
        stream: () => Stream.value([_entry('x', DateTime(2026, 9, 30))]),
      );
      expect(find.text('day ago'), findsOneWidget);
    });

    testWidgets('0 days reads "Today"', (tester) async {
      await _pump(
        tester,
        stream: () => Stream.value([_entry('y', DateTime(2026, 10, 1, 1))]),
      );
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('days ago'), findsNothing);
    });
  });

  group('actions', () {
    testWidgets('Test Now opens the test flow', (tester) async {
      await _pump(tester);
      await tester.tap(find.text('Test Now'));
      await tester.pumpAndSettle();
      expect(find.byType(StartTestPage), findsOneWidget);
    });

    testWidgets('Consult a Doctor opens Care through onOpenCare', (
      tester,
    ) async {
      var opened = 0;
      await _pump(tester, onOpenCare: () => opened++);
      await tester.tap(find.text('Consult a Doctor'));
      expect(opened, 1);
    });

    testWidgets('the avatar switches to Settings through onOpenSettings', (
      tester,
    ) async {
      var opened = 0;
      await _pump(tester, onOpenSettings: () => opened++);
      await tester.tap(find.byKey(const Key('home-avatar')));
      await tester.pumpAndSettle();
      expect(opened, 1);
      // A tab switch, never a route pushed inside the Home tab (ELE-105).
      expect(find.byType(AccountSettingsPage), findsNothing);
    });

    testWidgets('View all switches to History through onOpenHistory', (
      tester,
    ) async {
      var opened = 0;
      await _pump(tester, onOpenHistory: () => opened++);
      await tester.tap(find.text('View all'));
      await tester.pumpAndSettle();
      expect(opened, 1);
      // A tab switch, never a route pushed inside the Home tab (ELE-105).
      expect(find.byType(HistoryPage), findsNothing);
    });
  });

  group('trend charts', () {
    testWidgets('draw oldest to newest with the SCORING thresholds', (
      tester,
    ) async {
      await _pump(tester);
      final charts = _charts(tester);
      expect(charts.length, 2);
      final ph = charts[0];
      final conc = charts[1];
      expect(ph.points.map((p) => p.value), [7.2, 8.1, 7.4]);
      expect(conc.points.map((p) => p.value), [22, 28, 34]);
      expect(ph.referenceLow, 7.2);
      expect(conc.referenceLow, 16);
      expect(ph.referenceHigh, isNull);
      expect(conc.referenceHigh, isNull);
    });

    testWidgets('latest value and an M3 status pill per card', (tester) async {
      await _pump(tester);
      expect(find.text('pH Level Trend'), findsOneWidget);
      expect(find.text('Sperm Concentration'), findsOneWidget);
      expect(find.text('7.4'), findsWidgets);
      expect(find.text('34 M/mL'), findsOneWidget);
      expect(find.text('Normal'), findsOneWidget);
      expect(find.text('Optimal'), findsOneWidget);
      expect(find.textContaining('7.2'), findsWidgets);
      expect(find.textContaining('16'), findsWidgets);
    });

    testWidgets('card headers stay on one line at 393 px', (tester) async {
      await _pump(tester);
      for (final title in ['pH Level Trend', 'Sperm Concentration']) {
        final text = tester.widget<Text>(find.text(title));
        expect(text.style?.fontSize, 15);
        expect(text.style?.fontWeight, FontWeight.w600);
        // One line: the rendered height is a single line height.
        final lineHeight = 15 * (text.style!.height ?? 1.4);
        expect(
          tester.getSize(find.text(title)).height,
          lessThanOrEqualTo(lineHeight * 1.2),
        );
      }
      final pills = find.byType(StatusPill);
      expect(pills, findsNWidgets(2));
      for (final pill in tester.widgetList<StatusPill>(pills)) {
        expect(pill.size, StatusPillSize.compact);
      }
    });

    testWidgets('values below the thresholds read "Low"', (tester) async {
      await _pump(
        tester,
        stream: () => Stream.value([
          _entry('z', DateTime(2026, 9, 27), ph: 7.1, conc: 15),
        ]),
      );
      expect(find.text('Low'), findsNWidgets(2));
      expect(find.text('Normal'), findsNothing);
      expect(find.text('Optimal'), findsNothing);
    });

    testWidgets('exactly at the thresholds is still in range', (tester) async {
      await _pump(
        tester,
        stream: () => Stream.value([
          _entry('z', DateTime(2026, 9, 27), ph: 7.2, conc: 16),
        ]),
      );
      expect(find.text('Normal'), findsOneWidget);
      expect(find.text('Optimal'), findsOneWidget);
    });

    testWidgets('keeps only the five newest readings', (tester) async {
      final many = [
        for (var i = 7; i >= 1; i--) _entry('e$i', DateTime(2026, 9, i)),
      ];
      await _pump(tester, stream: () => Stream.value(many));
      for (final c in _charts(tester)) {
        expect(c.points.length, 5);
      }
    });

    testWidgets('carry the disclaimer', (tester) async {
      await _pump(tester);
      expect(
        find.text('Screening support only, not a diagnosis.'),
        findsOneWidget,
      );
    });
  });

  group('metrics fallback (D7)', () {
    testWidgets('calls fillMetrics only for entries without metrics', (
      tester,
    ) async {
      final asked = <String>[];
      final entries = [
        _entry('new', DateTime(2026, 9, 27), ph: 7.4, conc: 34),
        _entry('old', DateTime(2026, 9, 20), ph: null, conc: null),
      ];
      await _pump(
        tester,
        stream: () => Stream.value(entries),
        fill: (e) async {
          asked.add(e.id);
          return e.mergeAssessment({'phLevel': 7.0, 'spermConcentration': 20});
        },
      );
      await tester.pump();
      expect(asked, ['old']);
      // The filled values reach the charts.
      expect(_charts(tester)[0].points.map((p) => p.value), [7.0, 7.4]);
    });

    testWidgets('does not refetch the same entry on later snapshots', (
      tester,
    ) async {
      final controller = StreamController<List<HistoryEntry>>();
      addTearDown(controller.close);
      var calls = 0;
      final old = _entry('old', DateTime(2026, 9, 20), ph: null, conc: null);
      await _pump(
        tester,
        stream: () => controller.stream,
        fill: (e) async {
          calls++;
          return e.mergeAssessment({'phLevel': 7.0, 'spermConcentration': 20});
        },
      );
      controller.add([old]);
      await tester.pump();
      await tester.pump();
      controller.add([old]);
      await tester.pump();
      await tester.pump();
      expect(calls, 1);
    });

    testWidgets('a failed lookup leaves the entry out of the charts only', (
      tester,
    ) async {
      final entries = [
        _entry('ok', DateTime(2026, 9, 27)),
        _entry('bad', DateTime(2026, 9, 20), ph: null, conc: null),
      ];
      await _pump(
        tester,
        stream: () => Stream.value(entries),
        fill: (e) async => throw Exception('offline'),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      // One result left, so the cards show the first-result note (ELE-140).
      expect(find.byType(TrendChart), findsNothing);
      expect(find.text('First result: Sep 27'), findsNWidgets(2));
      // The calendar and Last Check still use both entries.
      expect(find.text('Last Check:'), findsOneWidget);
    });
  });

  group('states', () {
    testWidgets('loading shows skeleton cards, not a page spinner', (
      tester,
    ) async {
      final controller = StreamController<List<HistoryEntry>>();
      addTearDown(controller.close);
      await _pump(tester, stream: () => controller.stream);
      expect(find.byKey(const Key('home-skeleton')), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('empty shows "No tests yet" and a Test Now button', (
      tester,
    ) async {
      await _pump(tester, stream: () => Stream.value(const []));
      expect(find.text('No tests yet'), findsOneWidget);
      expect(find.text('Last Check:'), findsNothing);
      expect(find.byType(TrendChart), findsNothing);
      // The header action and the empty-state action.
      expect(find.text('Test Now'), findsNWidgets(2));
      await tester.tap(find.text('Test Now').last);
      await tester.pumpAndSettle();
      expect(find.byType(StartTestPage), findsOneWidget);
    });

    testWidgets('error shows a message and Retry resubscribes', (tester) async {
      var subscriptions = 0;
      await _pump(
        tester,
        stream: () {
          subscriptions++;
          return subscriptions == 1
              ? Stream.error(Exception('boom'))
              : Stream.value(_entries);
        },
      );
      expect(find.text('Could not load your history'), findsOneWidget);
      expect(find.textContaining('boom'), findsNothing);

      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump();
      expect(subscriptions, 2);
      expect(find.text('Could not load your history'), findsNothing);
      expect(find.text('Last Check:'), findsOneWidget);
    });
    testWidgets('an error after data keeps the data and shows a notice', (
      tester,
    ) async {
      final first = StreamController<List<HistoryEntry>>();
      addTearDown(first.close);
      var subscriptions = 0;
      await _pump(
        tester,
        stream: () {
          subscriptions++;
          return subscriptions == 1 ? first.stream : Stream.value(_entries);
        },
      );
      first.add(_entries);
      await tester.pump();
      await tester.pump();
      expect(find.text('Last Check:'), findsOneWidget);
      first.addError(StateError('boom'));
      await tester.pump();
      await tester.pump();
      // The earlier data stays; no card replaces it.
      expect(find.text('Last Check:'), findsOneWidget);
      expect(find.text('Could not load your history'), findsNothing);
      expect(find.byKey(const Key('app-notice-error')), findsOneWidget);
      expect(find.text('Could not refresh your history.'), findsOneWidget);
      expect(find.textContaining('boom'), findsNothing);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.widgetWithText(SnackBarAction, 'Retry'));
      await tester.pump();
      await tester.pump();
      expect(subscriptions, 2);
      expect(find.text('Last Check:'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('app-notice-error')), findsNothing);
    });
  });

  group('earlier weeks', () {
    testWidgets('an older test day is marked after swiping back', (
      tester,
    ) async {
      await _pump(tester);
      await tester.fling(find.byType(PageView), const Offset(300, 0), 1000);
      await tester.pumpAndSettle();
      final zmen = AppTheme.light.extension<ZmenColors>()!;
      // Week of 20 Sep holds entry "b".
      expect(find.text('Sep 20 - 26'), findsOneWidget);
      expect(_circleColor(tester, 'day-2026-09-20'), zmen.calendarPast);
    });

    testWidgets('asks the repository for 60 entries', (tester) async {
      final repo = _LimitRecordingRepository();
      tester.view.physicalSize = const Size(393, 1500);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) =>
              withFakeServices(child!, assessments: repo),
          home: HomePage(userName: 'Username', clock: _clock),
        ),
      );
      await tester.pump();
      expect(repo.limits, [60]);
    });

    testWidgets('resolves metrics for only the newest 8 of 60 entries', (
      tester,
    ) async {
      final asked = <String>[];
      final entries = [
        for (var i = 0; i < 60; i++)
          _entry(
            'e$i',
            DateTime(2026, 9, 30).subtract(Duration(days: i)),
            ph: null,
            conc: null,
          ),
      ];
      await _pump(
        tester,
        stream: () => Stream.value(entries),
        fill: (e) async {
          asked.add(e.id);
          return e;
        },
      );
      await tester.pump();
      expect(asked, [for (var i = 0; i < 8; i++) 'e$i']);
    });
  });
}

class _LimitRecordingRepository extends FakeProAssessmentRepository {
  final limits = <int>[];

  @override
  Stream<List<HistoryEntry>> watchHistory({int limit = 20}) {
    limits.add(limit);
    return super.watchHistory(limit: limit);
  }
}

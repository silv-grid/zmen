import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/history/presentation/history_data.dart';
import 'package:zmen_mobile/features/history/presentation/history_detail_page.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';

import 'helpers/fake_app_services.dart';

/// Thursday 1 October 2026, morning: the day in `ui/main/History.png`.
DateTime _clock() => DateTime(2026, 10, 1, 9, 30);

HistoryEntry _entry(
  String id,
  DateTime? at, {
  double? ph = 7.4,
  double? conc = 42,
  double? viscosity = 55,
  String badge = 'low',
}) => HistoryEntry(
  id: id,
  title: 'Assessment',
  result: badge == 'high' ? 'BPH' : 'Normal',
  resultBadge: badge,
  sourceId: id,
  createdAt: at,
  phLevel: ph,
  spermConcentration: conc,
  viscosity: viscosity,
);

final _entries = [
  _entry('today', DateTime(2026, 10, 1, 9, 14), viscosity: null),
  _entry('bph', DateTime(2026, 9, 29, 20, 2), ph: 7.0, conc: 12, badge: 'high'),
  _entry('old', DateTime(2026, 8, 4, 14, 15), ph: 8.1, conc: 22.5),
];

Future<void> _pump(
  WidgetTester tester, {
  Stream<List<HistoryEntry>> Function()? stream,
  Future<HistoryEntry> Function(HistoryEntry)? fill,
  void Function(HistoryEntry)? onOpen,
}) async {
  tester.view.physicalSize = const Size(393, 2200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: Navigator(
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (_) => HistoryPage(
            historyStream: stream ?? () => Stream.value(_entries),
            fillMetrics: fill ?? (e) async => e,
            clock: _clock,
            onOpenEntry: onOpen,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Finder _in(String id) => find.byKey(Key('history-entry-$id'));

Color? _iconColor(WidgetTester tester, String id, IconData icon) => tester
    .widget<Icon>(find.descendant(of: _in(id), matching: find.byIcon(icon)))
    .color;

void main() {
  group('groupByDay', () {
    test('groups by calendar day, newest day and entry first', () {
      final groups = groupByDay([
        _entry('a', DateTime(2026, 9, 29, 8)),
        _entry('b', DateTime(2026, 10, 1, 7)),
        _entry('c', DateTime(2026, 9, 29, 20)),
      ], _clock());
      expect(groups.map((g) => g.day), [
        DateTime(2026, 10, 1),
        DateTime(2026, 9, 29),
      ]);
      expect(groups[1].entries.map((e) => e.id), ['c', 'a']);
    });

    test('only the group for the clock day is today', () {
      final groups = groupByDay(_entries, _clock());
      expect(groups.map((g) => g.isToday), [true, false, false]);
    });

    test('an entry without a timestamp goes first under today', () {
      final groups = groupByDay([
        _entry('dated', DateTime(2026, 10, 1, 8)),
        _entry('pending', null),
        _entry('older', DateTime(2026, 9, 1)),
      ], _clock());
      expect(groups.first.isToday, isTrue);
      expect(groups.first.entries.map((e) => e.id), ['pending', 'dated']);
    });

    test('a pending entry creates the today group when there is none', () {
      final groups = groupByDay([_entry('pending', null)], _clock());
      expect(groups.single.isToday, isTrue);
      expect(groups.single.day, DateTime(2026, 10, 1));
    });

    test('no entries, no groups', () {
      expect(groupByDay(const [], _clock()), isEmpty);
    });
  });

  group('formats', () {
    test('day, time, pH and concentration', () {
      expect(dayLabel(DateTime(2026, 10, 1)), 'Thu, Oct 1');
      expect(dayLabel(DateTime(2026, 9, 29)), 'Tue, Sep 29');
      expect(timeLabel(DateTime(2026, 10, 1, 9, 14)), '9:14 AM');
      expect(timeLabel(DateTime(2026, 10, 1, 0, 5)), '12:05 AM');
      expect(timeLabel(DateTime(2026, 10, 1, 12, 0)), '12:00 PM');
      expect(timeLabel(DateTime(2026, 10, 1, 20, 2)), '8:02 PM');
      expect(timeLabel(null), 'Just now');
      expect(phLabel(7.44), '7.4');
      expect(trimmedNumber(42), '42');
      expect(trimmedNumber(22.5), '22.5');
    });
  });

  group('outliers', () {
    test('uses the WHO reference on the stored values', () {
      final low = outliers(_entry('a', null, ph: 7.0, conc: 12));
      expect(low.ph, isTrue);
      expect(low.concentration, isTrue);
      // pH 8.1 is within SCORING (>= 7.2); it must not be flagged.
      final high = outliers(_entry('b', null, ph: 8.1, conc: 20));
      expect(high.ph, isFalse);
      expect(high.concentration, isFalse);
    });

    test('unknown metrics are never flagged', () {
      final o = outliers(_entry('a', null, ph: null, conc: null));
      expect(o.ph, isFalse);
      expect(o.concentration, isFalse);
    });
  });

  group('HistoryPage', () {
    testWidgets('shows a day header per group and TODAY only on today', (
      tester,
    ) async {
      await _pump(tester);
      expect(find.text('Thu, Oct 1'), findsOneWidget);
      expect(find.text('Tue, Sep 29'), findsOneWidget);
      expect(find.text('Tue, Aug 4'), findsOneWidget);
      expect(find.text('TODAY'), findsOneWidget);
    });

    testWidgets('card shows time, verdict pill and metrics', (tester) async {
      await _pump(tester);
      expect(find.text('9:14 AM'), findsOneWidget);
      expect(find.text('8:02 PM'), findsOneWidget);
      expect(find.text('Normal'), findsNWidgets(2));
      expect(find.text('BPH Flagged'), findsOneWidget);

      expect(
        find.descendant(of: _in('today'), matching: find.text('7.4')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _in('today'), matching: find.text('42')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _in('old'), matching: find.text('22.5')),
        findsOneWidget,
      );
      expect(find.textContaining('M/mL', findRichText: true), findsNWidgets(3));
      expect(find.text('View report'), findsNWidgets(3));
    });

    testWidgets('viscosity: stored value, or Not recorded when null', (
      tester,
    ) async {
      await _pump(tester);
      expect(
        find.descendant(of: _in('today'), matching: find.text('Not recorded')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _in('bph'), matching: find.text('55')),
        findsOneWidget,
      );
    });

    testWidgets('tints an icon only when its value is outside the WHO range', (
      tester,
    ) async {
      await _pump(tester);
      // bph: pH 7.0 and 12 M/mL are both out of range.
      expect(
        _iconColor(tester, 'bph', Icons.science_outlined),
        AppColors.error,
      );
      expect(_iconColor(tester, 'bph', Icons.bubble_chart), AppColors.error);
      // old: pH 8.1 is in range per SCORING, so it stays untinted.
      expect(
        _iconColor(tester, 'old', Icons.science_outlined),
        AppColors.primary,
      );
      // Viscosity is never tinted.
      expect(
        _iconColor(tester, 'bph', Icons.water_drop_outlined),
        AppColors.primary,
      );
      // The values stay dark.
      final value = tester.widget<Text>(
        find.descendant(of: _in('bph'), matching: find.text('12')),
      );
      expect(value.style?.color, AppColors.onSurface);
    });

    testWidgets('an old entry is filled once through the fallback', (
      tester,
    ) async {
      final controller = StreamController<List<HistoryEntry>>();
      addTearDown(controller.close);
      var calls = 0;
      final bare = _entry('legacy', DateTime(2026, 9, 1), ph: null, conc: null);
      await _pump(
        tester,
        stream: () => controller.stream,
        fill: (e) async {
          calls++;
          return _entry(e.id, e.createdAt, ph: 7.6, conc: 30);
        },
      );
      controller.add([bare]);
      await tester.pump();
      await tester.pump();
      controller.add([bare]);
      await tester.pump();
      await tester.pump();
      expect(calls, 1);
      expect(
        find.descendant(of: _in('legacy'), matching: find.text('7.6')),
        findsOneWidget,
      );
    });

    testWidgets('entries that already have metrics never call the fallback', (
      tester,
    ) async {
      var calls = 0;
      await _pump(
        tester,
        fill: (e) async {
          calls++;
          return e;
        },
      );
      expect(calls, 0);
    });

    testWidgets('only the bare entry among complete ones is filled', (
      tester,
    ) async {
      var calls = 0;
      final filledIds = <String>[];
      final bare = _entry('legacy', DateTime(2026, 9, 1), ph: null, conc: null);
      await _pump(
        tester,
        stream: () => Stream.value([_entries.first, bare]),
        fill: (e) async {
          calls++;
          filledIds.add(e.id);
          return e;
        },
      );
      expect(calls, 1);
      expect(filledIds, ['legacy']);
    });

    testWidgets('tint follows the values, not the verdict badge', (
      tester,
    ) async {
      await _pump(
        tester,
        stream: () => Stream.value([
          // Verdict Normal, but the values are outside the WHO range.
          _entry('lowOut', DateTime(2026, 9, 28), ph: 7.0, conc: 12),
          // Verdict BPH, but the values are within the WHO range.
          _entry(
            'highIn',
            DateTime(2026, 9, 27),
            ph: 7.4,
            conc: 42,
            badge: 'high',
          ),
        ]),
      );
      expect(
        _iconColor(tester, 'lowOut', Icons.science_outlined),
        AppColors.error,
      );
      expect(_iconColor(tester, 'lowOut', Icons.bubble_chart), AppColors.error);
      expect(
        _iconColor(tester, 'highIn', Icons.science_outlined),
        AppColors.primary,
      );
      expect(
        _iconColor(tester, 'highIn', Icons.bubble_chart),
        AppColors.primary,
      );
    });

    testWidgets('a failed fallback degrades to dashes without crashing', (
      tester,
    ) async {
      final bare = _entry('legacy', DateTime(2026, 9, 1), ph: null, conc: null);
      await _pump(
        tester,
        stream: () => Stream.value([bare]),
        fill: (_) async => throw StateError('offline'),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.descendant(of: _in('legacy'), matching: find.text('-')),
        findsNWidgets(2),
      );
      expect(
        _iconColor(tester, 'legacy', Icons.science_outlined),
        AppColors.primary,
      );
    });

    testWidgets('loading shows skeleton cards and no spinner', (tester) async {
      final controller = StreamController<List<HistoryEntry>>();
      addTearDown(controller.close);
      await _pump(tester, stream: () => controller.stream);
      expect(find.byKey(const Key('history-skeleton-0')), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('empty state offers Test Now', (tester) async {
      await _pump(tester, stream: () => Stream.value(const []));
      expect(find.text('No tests yet'), findsOneWidget);
      expect(find.text('Test Now'), findsOneWidget);
      expect(find.text('TODAY'), findsNothing);
    });

    testWidgets('error shows Retry, which resubscribes', (tester) async {
      var subscriptions = 0;
      await _pump(
        tester,
        stream: () {
          subscriptions++;
          return subscriptions == 1
              ? Stream.error(StateError('boom'))
              : Stream.value(_entries);
        },
      );
      expect(find.text('Could not load your history'), findsOneWidget);
      expect(find.textContaining('boom'), findsNothing);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Thu, Oct 1'), findsOneWidget);
      expect(subscriptions, 2);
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
      expect(find.text('Thu, Oct 1'), findsOneWidget);
      first.addError(StateError('boom'));
      await tester.pump();
      await tester.pump();
      // The earlier data stays; no card replaces it.
      expect(find.text('Thu, Oct 1'), findsOneWidget);
      expect(find.text('Could not load your history'), findsNothing);
      expect(find.byKey(const Key('app-notice-error')), findsOneWidget);
      expect(find.text('Could not refresh your history.'), findsOneWidget);
      expect(find.textContaining('boom'), findsNothing);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.widgetWithText(SnackBarAction, 'Retry'));
      await tester.pump();
      await tester.pump();
      expect(subscriptions, 2);
      expect(find.text('Thu, Oct 1'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('app-notice-error')), findsNothing);
    });

    testWidgets('device kit section and both footer sentences', (tester) async {
      await _pump(tester);
      expect(find.text('Zmen Device Kit Results'), findsOneWidget);
      expect(find.textContaining('No device kit results'), findsOneWidget);
      expect(
        find.textContaining('Screening support only, not a diagnosis'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Always consult a certified urologist'),
        findsOneWidget,
      );
      // The device kit section sits above the footer.
      expect(
        tester.getTopLeft(find.text('Zmen Device Kit Results')).dy,
        lessThan(
          tester.getTopLeft(find.textContaining('Screening support only')).dy,
        ),
      );
    });

    testWidgets('empty state keeps the footer and the kit section', (
      tester,
    ) async {
      await _pump(tester, stream: () => Stream.value(const []));
      expect(find.text('Zmen Device Kit Results'), findsOneWidget);
      expect(
        find.textContaining('Screening support only, not a diagnosis'),
        findsOneWidget,
      );
    });

    testWidgets('View report opens the entry', (tester) async {
      HistoryEntry? opened;
      await _pump(tester, onOpen: (e) => opened = e);
      await tester.tap(
        find.descendant(of: _in('bph'), matching: find.text('View report')),
      );
      await tester.pump();
      expect(opened?.id, 'bph');
    });

    testWidgets('View report opens HistoryDetailPage by default', (
      tester,
    ) async {
      // The default fake repository has no assessment, so the lookup is null.
      await _pump(tester);
      expect(find.byType(HistoryDetailPage), findsNothing);
      await tester.tap(
        find.descendant(of: _in('bph'), matching: find.text('View report')),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byType(HistoryDetailPage), findsOneWidget);
      expect(
        tester
            .widget<HistoryDetailPage>(find.byType(HistoryDetailPage))
            .entry
            .id,
        'bph',
      );
    });
  });
}

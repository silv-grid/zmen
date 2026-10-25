import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';

import 'helpers/fake_app_services.dart';

/// ELE-107 QA finding: once the refresh notice is dismissed, the page itself
/// keeps a Retry for as long as an error stands over earlier data.

DateTime _clock() => DateTime(2026, 10, 1, 9, 30);

HistoryEntry _entry(String id, DateTime at) => HistoryEntry(
  id: id,
  title: 'Assessment',
  result: 'Normal',
  resultBadge: 'low',
  sourceId: id,
  createdAt: at,
  phLevel: 7.4,
  spermConcentration: 42,
  viscosity: 55,
);

final _entries = [_entry('today', DateTime(2026, 10, 1, 9, 14))];

final _line = find.byKey(const Key('stale-data-line'));
final _retry = find.byKey(const Key('stale-data-retry'));
final _notice = find.byKey(const Key('app-notice-error'));

Future<void> _pumpPage(
  WidgetTester tester,
  String page,
  Stream<List<HistoryEntry>> Function() stream,
) async {
  tester.view.physicalSize = const Size(393, 1500);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: page == 'History'
          ? HistoryPage(
              historyStream: stream,
              fillMetrics: (e) async => e,
              clock: _clock,
            )
          : HomePage(
              historyStream: stream,
              fillMetrics: (e) async => e,
              userName: 'Username',
              clock: _clock,
            ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> _pumpTwice(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

/// Data on screen, then the stream fails and the notice is dismissed.
Future<void> _failAndDismiss(
  WidgetTester tester,
  StreamController<List<HistoryEntry>> first,
) async {
  first.add(_entries);
  await _pumpTwice(tester);
  first.addError(StateError('boom'));
  await _pumpTwice(tester);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.byIcon(Icons.close));
  await tester.pumpAndSettle();
  expect(_notice, findsNothing);
}

void main() {
  for (final page in ['Home', 'History']) {
    group('$page stale-data line', () {
      late StreamController<List<HistoryEntry>> first;
      late List<StreamController<List<HistoryEntry>>> later;
      var subscriptions = 0;

      Stream<List<HistoryEntry>> Function() source() {
        subscriptions = 0;
        first = StreamController<List<HistoryEntry>>();
        later = [];
        return () {
          subscriptions++;
          if (subscriptions == 1) return first.stream;
          final c = StreamController<List<HistoryEntry>>();
          later.add(c);
          return c.stream;
        };
      }

      tearDown(() async {
        await first.close();
        for (final c in later) {
          await c.close();
        }
      });

      testWidgets('is absent while the page has no error', (tester) async {
        await _pumpPage(tester, page, source());
        first.add(_entries);
        await _pumpTwice(tester);
        expect(_line, findsNothing);
      });

      testWidgets('Retry stays reachable after the notice is dismissed', (
        tester,
      ) async {
        await _pumpPage(tester, page, source());
        await _failAndDismiss(tester, first);
        expect(_line, findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('Could not load your history'), findsNothing);

        await tester.tap(_retry);
        await tester.pump();
        expect(subscriptions, 2);
      });

      testWidgets('shows the busy state while the retry is in flight', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await _pumpPage(tester, page, source());
        await _failAndDismiss(tester, first);

        await tester.tap(_retry);
        await tester.pump();
        expect(
          find.descendant(
            of: _line,
            matching: find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );
        await tester.pump();
        expect(tester.getSemantics(_retry).label, 'Retry, loading');
        semantics.dispose();
      });

      testWidgets('ignores a second tap while the retry is in flight', (
        tester,
      ) async {
        await _pumpPage(tester, page, source());
        await _failAndDismiss(tester, first);

        await tester.tap(_retry);
        await tester.pump();
        await tester.tap(_retry, warnIfMissed: false);
        await tester.pump();
        expect(subscriptions, 2);
      });

      testWidgets('goes away on the next good snapshot', (tester) async {
        await _pumpPage(tester, page, source());
        await _failAndDismiss(tester, first);

        await tester.tap(_retry);
        await tester.pump();
        later.single.add(_entries);
        await _pumpTwice(tester);
        expect(_line, findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      });

      testWidgets('returns to idle when the retry fails again', (tester) async {
        await _pumpPage(tester, page, source());
        await _failAndDismiss(tester, first);

        await tester.tap(_retry);
        await tester.pump();
        later.single.addError(StateError('still down'));
        await _pumpTwice(tester);
        expect(_line, findsOneWidget);
        expect(
          find.descendant(
            of: _line,
            matching: find.byType(CircularProgressIndicator),
          ),
          findsNothing,
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(_retry);
        await tester.pump();
        expect(subscriptions, 3);
      });

      testWidgets('is not shown when there is no data, the card stays', (
        tester,
      ) async {
        await _pumpPage(tester, page, source());
        first.addError(StateError('boom'));
        await _pumpTwice(tester);
        expect(find.text('Could not load your history'), findsOneWidget);
        expect(_line, findsNothing);
      });
    });
  }
}

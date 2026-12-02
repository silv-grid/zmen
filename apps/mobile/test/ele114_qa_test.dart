import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';
import 'package:zmen_mobile/features/kit/presentation/buy_kit_page.dart';

import 'helpers/fake_app_services.dart';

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

Future<void> _pump(
  WidgetTester tester,
  Stream<List<HistoryEntry>> Function() stream, {
  double scale = 1.0,
}) async {
  tester.view.physicalSize = const Size(393, 2200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: fakeServicesBuilder(context, child),
      ),
      home: HistoryPage(
        historyStream: stream,
        fillMetrics: (e) async => e,
        clock: () => DateTime(2026, 10, 1, 9, 30),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// Every string the removed section and its empty note used to show.
void _expectNoKitSection() {
  expect(find.textContaining('Device Kit', findRichText: true), findsNothing);
  expect(find.textContaining('device kit', findRichText: true), findsNothing);
  expect(find.textContaining('hardware kit', findRichText: true), findsNothing);
  expect(find.textContaining('sync', findRichText: true), findsNothing);
  expect(
    find.bySemanticsLabel(RegExp('kit', caseSensitive: false)),
    findsNothing,
  );
}

void _expectDisclaimer() {
  expect(
    find.textContaining('Screening support only, not a diagnosis'),
    findsOneWidget,
  );
}

void main() {
  group('ELE-114 History without the device kit section', () {
    testWidgets('data state: no heading, no empty note, tests and disclaimer', (
      tester,
    ) async {
      await _pump(
        tester,
        () => Stream.value([_entry('a', DateTime(2026, 10, 1, 9, 14))]),
      );
      _expectNoKitSection();
      expect(find.text('Thu, Oct 1'), findsOneWidget);
      expect(find.text('View report'), findsOneWidget);
      _expectDisclaimer();
    });

    testWidgets('empty state: no kit section, disclaimer stays', (
      tester,
    ) async {
      await _pump(tester, () => Stream.value(const []));
      _expectNoKitSection();
      expect(find.text('No tests yet'), findsOneWidget);
      _expectDisclaimer();
    });

    testWidgets('error state: no kit section, Retry offered', (tester) async {
      await _pump(tester, () => Stream.error(StateError('boom')));
      _expectNoKitSection();
      expect(find.text('Could not load your history'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      _expectDisclaimer();
    });

    testWidgets('loading state: no kit section, disclaimer stays', (
      tester,
    ) async {
      final c = StreamController<List<HistoryEntry>>();
      addTearDown(c.close);
      await _pump(tester, () => c.stream);
      _expectNoKitSection();
      _expectDisclaimer();
    });

    testWidgets('stale state keeps data, stale line, and no kit section', (
      tester,
    ) async {
      final c = StreamController<List<HistoryEntry>>();
      addTearDown(c.close);
      await _pump(tester, () => c.stream);
      c.add([_entry('a', DateTime(2026, 10, 1, 9, 14))]);
      await tester.pump();
      await tester.pump();
      c.addError(StateError('boom'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Thu, Oct 1'), findsOneWidget);
      expect(find.text('Could not refresh your history.'), findsOneWidget);
      _expectNoKitSection();
      _expectDisclaimer();
      await tester.pump(const Duration(seconds: 10));
    });

    // The entry card itself overflows by 20px at 1.5x (pre-existing, reported
    // separately), so the scaled check uses the empty state.
    testWidgets('1.5x text scale, empty state: no overflow, no kit section', (
      tester,
    ) async {
      await _pump(tester, () => Stream.value(const []), scale: 1.5);
      expect(tester.takeException(), isNull);
      _expectNoKitSection();
      _expectDisclaimer();
    });

    test('history_page.dart no longer mentions the kit', () {
      final src = File(
        'lib/features/history/presentation/history_page.dart',
      ).readAsStringSync();
      expect(src.toLowerCase(), isNot(contains('devicekit')));
      expect(src.toLowerCase(), isNot(contains('device kit')));
      expect(src, isNot(contains('InfoNote')));
    });

    testWidgets('the Buy Kit placeholder page is untouched', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: fakeServicesBuilder,
          home: const BuyKitPage(),
        ),
      );
      await tester.pump();
      expect(find.text('Coming To You Soon'), findsOneWidget);
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/trend_card.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/effective_text_size.dart';

/// ELE-140 (D15): a trend card with one result shows a short note instead of
/// a one-dot chart; two or more results keep the chart.
const _note = 'Your trend appears after your next test.';

HistoryEntry _entry(DateTime? at, double ph, double conc) => HistoryEntry(
  id: '${at?.millisecondsSinceEpoch}',
  title: 'Assessment',
  result: 'Normal',
  resultBadge: 'normal',
  sourceId: 'x',
  createdAt: at,
  phLevel: ph,
  spermConcentration: conc,
);

final _one = [_entry(DateTime(2026, 10, 1, 8), 7.4, 34)];
final _two = [
  _entry(DateTime(2026, 9, 20, 8), 7.3, 28),
  _entry(DateTime(2026, 10, 1, 8), 7.4, 34),
];

Future<void> _pump(
  WidgetTester tester,
  List<HistoryEntry> entries, {
  double width = 393,
  double scale = 1.0,
}) async {
  tester.view.physicalSize = Size(width, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Builder(
            builder: (context) => Column(
              children: [
                TrendCard.ph(context, entries),
                TrendCard.concentration(context, entries),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(loadBundledFonts);

  testWidgets('one result: note and first date, no chart', (tester) async {
    await _pump(tester, _one);
    expect(find.byType(TrendChart), findsNothing);
    expect(find.text(_note), findsNWidgets(2));
    expect(find.text('First result: Oct 1'), findsNWidgets(2));
    // Header and WHO legend stay.
    expect(find.text('pH Level Trend'), findsOneWidget);
    expect(find.text('7.4'), findsOneWidget);
    expect(find.text('Sperm Concentration'), findsOneWidget);
    expect(find.text('34 M/mL'), findsOneWidget);
    expect(find.text('WHO Lower Reference: ≥ 7.2'), findsOneWidget);
    expect(find.text('WHO Lower Reference: ≥ 16 M/mL'), findsOneWidget);
  });

  testWidgets('two results: chart, no note', (tester) async {
    await _pump(tester, _two);
    expect(find.byType(TrendChart), findsNWidgets(2));
    expect(find.text(_note), findsNothing);
    expect(find.textContaining('First result'), findsNothing);
  });

  testWidgets('the one-result card is shorter than the chart card', (
    tester,
  ) async {
    await _pump(tester, _two);
    final chartHeight = tester.getSize(find.byType(TrendCard).first).height;
    await _pump(tester, _one);
    final noteHeight = tester.getSize(find.byType(TrendCard).first).height;
    expect(noteHeight, lessThan(chartHeight));
  });

  testWidgets('one result with no date: note only, no date line', (
    tester,
  ) async {
    await _pump(tester, [_entry(null, 7.4, 34)]);
    expect(find.text(_note), findsNWidgets(2));
    expect(find.textContaining('First result'), findsNothing);
  });

  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('$width x$scale: note wraps between words, full size', (
        tester,
      ) async {
        await _pump(tester, _one, width: width, scale: scale);
        expect(tester.takeException(), isNull);
        for (final text in [_note, 'First result: Oct 1']) {
          final finder = find.text(text).first;
          expect(wordsAreWhole(tester, finder), isTrue, reason: text);
          final style = tester.widget<Text>(finder).style!;
          expect(
            effectiveTextSize(
              tester,
              finder,
              baseSize: style.fontSize!,
              scale: scale,
            ),
            style.fontSize! * scale,
            reason: text,
          );
        }
      });
    }
  }
}

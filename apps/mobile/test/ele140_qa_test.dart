import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/home/presentation/trend_card.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/effective_text_size.dart';
import 'helpers/fake_app_services.dart';

/// ELE-140 (QA, D15): a trend card with exactly one result keeps its header
/// and WHO legend and shows the first-result note instead of the chart. Two
/// or more results keep the chart; no results build no card.
const _note = 'Your trend appears after your next test.';

HistoryEntry _entry(DateTime? at, {double? ph, double? conc}) => HistoryEntry(
  id: 'e${at?.millisecondsSinceEpoch}-$ph-$conc',
  title: 'Assessment',
  result: 'Normal',
  resultBadge: 'normal',
  sourceId: 'x',
  createdAt: at,
  phLevel: ph,
  spermConcentration: conc,
);

final _oct1 = DateTime(2026, 10, 1, 8);
final _sep20 = DateTime(2026, 9, 20, 8);

Future<void> _pumpCards(
  WidgetTester tester, {
  required List<HistoryEntry> ph,
  required List<HistoryEntry> conc,
  double width = 393,
  double scale = 1.0,
}) async {
  tester.view.physicalSize = Size(width, 1600);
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
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageGutter,
          ),
          child: Builder(
            builder: (context) => Column(
              children: [
                if (ph.isNotEmpty) TrendCard.ph(context, ph),
                if (conc.isNotEmpty) TrendCard.concentration(context, conc),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Finder _inCard(int i, Finder matching) =>
    find.descendant(of: find.byType(TrendCard).at(i), matching: matching);

/// Header and legend rects of card [i], relative to the card's top-left.
Map<String, Rect> _headerRects(WidgetTester tester, int i, List<String> texts) {
  final origin = tester.getTopLeft(find.byType(TrendCard).at(i));
  return {
    for (final t in texts)
      // The first match is the header's; chart labels come later.
      t: tester.getRect(_inCard(i, find.text(t)).first).shift(-origin),
  };
}

void main() {
  setUpAll(loadBundledFonts);

  group('one result', () {
    testWidgets('each card: icon, note and date inside it, no chart', (
      tester,
    ) async {
      final one = [_entry(_oct1, ph: 7.4, conc: 34)];
      await _pumpCards(tester, ph: one, conc: one);
      expect(tester.takeException(), isNull);
      expect(find.byType(TrendChart), findsNothing);
      final primary = AppTheme.light.colorScheme.primary;
      for (var i = 0; i < 2; i++) {
        expect(_inCard(i, find.text(_note)), findsOneWidget);
        expect(_inCard(i, find.text('First result: Oct 1')), findsOneWidget);
        final icon = tester.widget<Icon>(
          _inCard(i, find.byIcon(Icons.show_chart)),
        );
        expect(icon.color, primary);
        // The icon sits left of the note, the date under the note.
        final iconRect = tester.getRect(_inCard(i, find.byType(Icon)));
        final note = tester.getRect(_inCard(i, find.text(_note)));
        final date = tester.getRect(
          _inCard(i, find.text('First result: Oct 1')),
        );
        expect(iconRect.right, lessThan(note.left));
        expect(date.top, greaterThanOrEqualTo(note.bottom - 0.5));
        expect(date.left, closeTo(note.left, 0.5));
      }
    });

    testWidgets('header and WHO legend sit exactly where the chart card has '
        'them', (tester) async {
      const texts = [
        'pH Level Trend',
        '7.4',
        'Normal',
        'WHO Lower Reference: ≥ 7.2',
      ];
      const concTexts = [
        'Sperm Concentration',
        '34 M/mL',
        'Optimal',
        'WHO Lower Reference: ≥ 16 M/mL',
      ];
      final latest = _entry(_oct1, ph: 7.4, conc: 34);
      final older = _entry(_sep20, ph: 7.3, conc: 28);

      await _pumpCards(tester, ph: [older, latest], conc: [older, latest]);
      final chartPh = _headerRects(tester, 0, texts);
      final chartConc = _headerRects(tester, 1, concTexts);

      await _pumpCards(tester, ph: [latest], conc: [latest]);
      expect(_headerRects(tester, 0, texts), chartPh);
      expect(_headerRects(tester, 1, concTexts), chartConc);
    });

    testWidgets('no empty band: the note ends one card padding above the '
        'card bottom, and the card is shorter than the chart card', (
      tester,
    ) async {
      final latest = _entry(_oct1, ph: 7.4, conc: 34);
      final older = _entry(_sep20, ph: 7.3, conc: 28);
      await _pumpCards(tester, ph: [older, latest], conc: [older, latest]);
      final chartHeights = [
        for (var i = 0; i < 2; i++)
          tester.getSize(find.byType(TrendCard).at(i)).height,
      ];

      await _pumpCards(tester, ph: [latest], conc: [latest]);
      for (var i = 0; i < 2; i++) {
        final card = tester.getRect(find.byType(TrendCard).at(i));
        final date = tester.getRect(
          _inCard(i, find.text('First result: Oct 1')),
        );
        // Card padding plus the 1 px border.
        expect(card.bottom - date.bottom, closeTo(AppSpacing.md + 1, 0.5));
        // The 130 px chart is gone; the note is far shorter.
        expect(card.height, lessThan(chartHeights[i] - 60));
      }
    });

    testWidgets('no date: the note stays, the date line is left out', (
      tester,
    ) async {
      final one = [_entry(null, ph: 6.9, conc: 12)];
      await _pumpCards(tester, ph: one, conc: one);
      expect(tester.takeException(), isNull);
      expect(find.text(_note), findsNWidgets(2));
      expect(find.textContaining('First result'), findsNothing);
      // The low result still shows its pill.
      expect(find.text('Low'), findsNWidgets(2));
      for (var i = 0; i < 2; i++) {
        final card = tester.getRect(find.byType(TrendCard).at(i));
        final icon = tester.getRect(_inCard(i, find.byType(Icon)));
        final note = tester.getRect(_inCard(i, find.text(_note)));
        final bottom = icon.bottom > note.bottom ? icon.bottom : note.bottom;
        expect(card.bottom - bottom, closeTo(AppSpacing.md + 1, 0.5));
      }
    });

    testWidgets('the date uses the chart label format (month, day)', (
      tester,
    ) async {
      final one = [_entry(DateTime(2026, 1, 9, 23, 59), ph: 7.4, conc: 34)];
      await _pumpCards(tester, ph: one, conc: one);
      expect(find.text('First result: Jan 9'), findsNWidgets(2));
    });
  });

  group('two or more results', () {
    for (final n in [2, 3, 7]) {
      testWidgets('$n results: 130 px chart with $n points, no note', (
        tester,
      ) async {
        final list = [
          for (var i = 0; i < n; i++)
            _entry(
              DateTime(2026, 9, 1 + i, 8),
              ph: 7.0 + i / 10,
              conc: 20.0 + i,
            ),
        ];
        await _pumpCards(tester, ph: list, conc: list);
        expect(find.text(_note), findsNothing);
        expect(find.byIcon(Icons.show_chart), findsNothing);
        final charts = tester.widgetList<TrendChart>(find.byType(TrendChart));
        expect(charts, hasLength(2));
        for (final c in charts) {
          expect(c.height, 130);
          expect(c.points, hasLength(n));
        }
      });
    }

    testWidgets('each card decides alone: pH 1 result, concentration 2', (
      tester,
    ) async {
      await _pumpCards(
        tester,
        ph: [_entry(_oct1, ph: 7.4)],
        conc: [_entry(_sep20, conc: 28), _entry(_oct1, conc: 34)],
      );
      expect(_inCard(0, find.text(_note)), findsOneWidget);
      expect(_inCard(0, find.byType(TrendChart)), findsNothing);
      expect(_inCard(1, find.byType(TrendChart)), findsOneWidget);
      expect(_inCard(1, find.text(_note)), findsNothing);
    });
  });

  group('Home', () {
    Future<void> pumpHome(WidgetTester tester, List<HistoryEntry> list) async {
      tester.view.physicalSize = const Size(393, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: fakeServicesBuilder,
          home: HomePage(
            // A fresh state per pump, so the new stream is read.
            key: UniqueKey(),
            historyStream: () => Stream.value(list),
            fillMetrics: (e) async => e,
            userName: 'Ada',
            clock: () => DateTime(2026, 10, 2, 9),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    testWidgets('one assessment: both cards show the note', (tester) async {
      await pumpHome(tester, [_entry(_oct1, ph: 7.4, conc: 34)]);
      expect(tester.takeException(), isNull);
      expect(find.byType(TrendCard), findsNWidgets(2));
      expect(find.byType(TrendChart), findsNothing);
      expect(find.text('First result: Oct 1'), findsNWidgets(2));
    });

    testWidgets('pH in two results, concentration in one, none without '
        'values: chart, note, and no card for a metric with no results', (
      tester,
    ) async {
      await pumpHome(tester, [
        _entry(_oct1, ph: 7.4, conc: 34),
        _entry(_sep20, ph: 7.3),
      ]);
      expect(find.byType(TrendCard), findsNWidgets(2));
      expect(_inCard(0, find.byType(TrendChart)), findsOneWidget);
      expect(_inCard(1, find.text('First result: Oct 1')), findsOneWidget);

      await pumpHome(tester, [_entry(_oct1, ph: 7.4)]);
      expect(find.byType(TrendCard), findsOneWidget);
      expect(find.text('Sperm Concentration'), findsNothing);
      expect(find.text(_note), findsOneWidget);
    });
  });

  group('text size', () {
    for (final width in [320.0, 393.0]) {
      for (final scale in [1.0, 1.5, 2.0]) {
        testWidgets('${width.toInt()} x$scale: note and date whole words, '
            'full size, inside the card', (tester) async {
          final one = [_entry(_oct1, ph: 7.4, conc: 34)];
          await _pumpCards(
            tester,
            ph: one,
            conc: one,
            width: width,
            scale: scale,
          );
          expect(tester.takeException(), isNull);
          for (var i = 0; i < 2; i++) {
            final card = tester.getRect(find.byType(TrendCard).at(i));
            for (final text in [_note, 'First result: Oct 1']) {
              final finder = _inCard(i, find.text(text));
              final why = 'card $i "$text"';
              expect(wordsAreWhole(tester, finder), isTrue, reason: why);
              final style = tester.widget<Text>(finder).style!;
              expect(
                effectiveTextSize(
                  tester,
                  finder,
                  baseSize: style.fontSize!,
                  scale: scale,
                ),
                closeTo(style.fontSize! * scale, 0.01),
                reason: why,
              );
              final r = tester.getRect(finder);
              expect(r.left, greaterThanOrEqualTo(card.left), reason: why);
              expect(r.right, lessThanOrEqualTo(card.right), reason: why);
            }
          }
        });
      }
    }
  });
}

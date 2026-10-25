import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/trend_card.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/effective_scale.dart';
import 'helpers/text_lines.dart';

/// ELE-120 (QA): trend titles stay on one line, left-aligned next to the
/// dot, and the large-text user never sees a smaller title than the default
/// user at 393 (15 px).
const _titleSize = 15.0;

HistoryEntry _entry() => HistoryEntry(
  id: 'a',
  title: 'Assessment',
  result: 'Normal',
  resultBadge: 'normal',
  sourceId: 'a',
  createdAt: DateTime(2026, 10, 1, 8),
  phLevel: 7.4,
  spermConcentration: 34,
);

Future<void> _cards(WidgetTester tester, double width, double scale) async {
  tester.view.physicalSize = Size(width, 1200);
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
                TrendCard.ph(context, [_entry()]),
                TrendCard.concentration(context, [_entry()]),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

const _titles = ['pH Level Trend', 'Sperm Concentration'];

void main() {
  setUpAll(loadBundledFonts);
  _layoutMatrix();

  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 1.5]) {
      // The Lead replaced "always one line" with "wraps between words, never
      // inside a word, at most 2 lines". 393 x1.0 keeps the single line.
      testWidgets('$width x$scale: titles break only between words', (
        tester,
      ) async {
        await _cards(tester, width, scale);
        for (final title in _titles) {
          final p = tester.renderObject<RenderParagraph>(find.text(title));
          expect(wordsAreWhole(p), isTrue, reason: title);
          expect(lineCount(p), lessThanOrEqualTo(2), reason: title);
          if (width == 393 && scale == 1.0) {
            expect(lineCount(p), 1, reason: title);
          }
        }
      });

      testWidgets('$width x$scale: effective title size is not below 15 px', (
        tester,
      ) async {
        await _cards(tester, width, scale);
        for (final title in _titles) {
          final size = effectiveSize(
            tester,
            find.text(title),
            baseSize: _titleSize,
            scale: scale,
          );
          // ignore: avoid_print
          print('QA120 $width x$scale "$title" effective $size px');
          expect(size, greaterThanOrEqualTo(_titleSize), reason: title);
        }
      });
    }
  }

  testWidgets('393 x1.0: titles unscaled and left-aligned beside the dot', (
    tester,
  ) async {
    await _cards(tester, 393, 1.0);
    final dot = find
        .byWidgetPredicate(
          (w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).shape == BoxShape.circle,
        )
        .first;
    for (final title in _titles) {
      expect(fitRatio(tester, find.text(title)), closeTo(1, 0.001));
    }
    final ph = find.text('pH Level Trend');
    // Short title, wide box: it hugs the dot rather than centring in the row.
    expect(
      tester.getRect(ph).left - tester.getRect(dot).right,
      closeTo(8, 0.5),
    );
  });

  testWidgets('320 x1.5: the status pill stacks under the row, right-aligned', (
    tester,
  ) async {
    await _cards(tester, 320, 1.5);
    final title = tester.getRect(find.text('Sperm Concentration'));
    final pill = tester.getRect(find.text('Optimal'));
    expect(pill.top, greaterThan(title.bottom));
    final card = tester.getRect(find.byType(TrendCard).last);
    expect(pill.right, lessThan(card.right));
    expect(title.left, greaterThan(card.left));
  });

  testWidgets('320 x1.0: title does not overlap the latest value', (
    tester,
  ) async {
    await _cards(tester, 320, 1.0);
    final title = tester.getRect(find.text('Sperm Concentration'));
    final value = tester.getRect(find.text('34 M/mL'));
    expect(title.right, lessThanOrEqualTo(value.left));
  });
}

/// ELE-120 (QA, re-verification): every layout the card can pick keeps whole
/// words, no overlap, nothing outside the card, and never paints value, pill
/// or title smaller than the 393 x1.0 size.
void _layoutMatrix() {
  for (final cfg in [(320.0, 1.0), (320.0, 1.5), (320.0, 2.0), (393.0, 1.5)]) {
    final (width, scale) = cfg;
    testWidgets('$width x$scale: no overlap, nothing outside the card, '
        'no shrunk text', (tester) async {
      await _cards(tester, width, scale);
      expect(tester.takeException(), isNull);
      final cards = find.byType(TrendCard);
      for (var i = 0; i < 2; i++) {
        final card = tester.getRect(cards.at(i));
        final title = find.text(_titles[i]);
        final parts = <String, Finder>{
          'title': title,
          // The pH chart repeats "7.4" as a small axis label; the header
          // value is the bold 15 px one.
          'value': find.byWidgetPredicate(
            (w) =>
                w is Text &&
                w.data == (i == 0 ? '7.4' : '34 M/mL') &&
                w.style?.fontSize == 15,
          ),
          'pill': find.text(i == 0 ? 'Normal' : 'Optimal'),
        };
        final rects = <String, Rect>{};
        parts.forEach((name, f) {
          expect(f, findsOneWidget, reason: '$i $name');
          final r = tester.getRect(f);
          rects[name] = r;
          expect(r.left, greaterThanOrEqualTo(card.left), reason: name);
          expect(r.right, lessThanOrEqualTo(card.right), reason: name);
          expect(fitRatio(tester, f), closeTo(1, 0.001), reason: name);
        });
        final names = rects.keys.toList();
        for (var a = 0; a < names.length; a++) {
          for (var b = a + 1; b < names.length; b++) {
            expect(
              rects[names[a]]!.overlaps(rects[names[b]]!),
              isFalse,
              reason: '${names[a]} overlaps ${names[b]}',
            );
          }
        }
        expect(
          wordsAreWhole(tester.renderObject<RenderParagraph>(title)),
          isTrue,
        );
      }
    });
  }
}

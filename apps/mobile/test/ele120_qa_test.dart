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

  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('$width x$scale: each title is one line', (tester) async {
        await _cards(tester, width, scale);
        for (final title in _titles) {
          expect(
            lineCount(tester.renderObject<RenderParagraph>(find.text(title))),
            1,
            reason: title,
          );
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

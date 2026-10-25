import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/trend_card.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/text_lines.dart';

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

/// ELE-120: a trend card title may wrap between words or scale down, but no
/// word may be split across lines. A word split over two lines yields two
/// selection boxes, so every word must have exactly one.
void main() {
  setUpAll(loadBundledFonts);

  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('trend titles keep every word whole at $width x$scale', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 852);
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
        for (final title in ['pH Level Trend', 'Sperm Concentration']) {
          final p = tester.renderObject<RenderParagraph>(find.text(title));
          var start = 0;
          for (final word in title.split(' ')) {
            final boxes = p.getBoxesForSelection(
              TextSelection(
                baseOffset: start,
                extentOffset: start + word.length,
              ),
            );
            expect(boxes.length, 1, reason: '"$word" of "$title" is split');
            start += word.length + 1;
          }
        }
      });
    }
  }
}

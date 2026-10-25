import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';

import 'helpers/fake_app_services.dart';
import 'helpers/bundled_fonts.dart';
import 'helpers/text_lines.dart';

/// ELE-108: the "Today" headline must never break inside the word.
void main() {
  setUpAll(loadBundledFonts);

  for (final c in [
    (width: 320.0, scale: 1.5),
    (width: 320.0, scale: 1.0),
    (width: 393.0, scale: 1.0),
  ]) {
    testWidgets('Today stays on one line at ${c.width} x${c.scale}', (
      tester,
    ) async {
      tester.view.physicalSize = Size(c.width, 1500);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final entry = HistoryEntry(
        id: 'a',
        title: 'Assessment',
        result: 'Normal',
        resultBadge: 'normal',
        sourceId: 'a',
        createdAt: DateTime(2026, 10, 1, 8),
        phLevel: 7.4,
        spermConcentration: 34,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(c.scale)),
            child: fakeServicesBuilder(context, child),
          ),
          home: HomePage(
            historyStream: () => Stream.value([entry]),
            fillMetrics: (e) async => e,
            userName: 'Username',
            clock: () => DateTime(2026, 10, 1, 9),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final render = tester.renderObject<RenderParagraph>(
        find.text('Today').last,
      );
      expect(lineCount(render), 1);
    });
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/effective_text_size.dart';
import 'helpers/fake_app_services.dart';
import 'helpers/text_lines.dart';

/// ELE-122: the Home action tile titles wrap between words at their natural
/// size. The large-text user never sees a title smaller than the 15 px the
/// default user sees at 393, nor smaller than the 11 px subtitle beside it.
const _titleSize = 15.0;
const _subtitleSize = 11.0;
const _titles = ['Test Now', 'Buy Testing Kit'];

Future<void> _home(WidgetTester tester, double width, double scale) async {
  tester.view.physicalSize = Size(width, 2400);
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
        ).copyWith(textScaler: TextScaler.linear(scale)),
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
}

void main() {
  setUpAll(loadBundledFonts);

  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('$width x$scale: titles whole, full size, above subtitle', (
        tester,
      ) async {
        await _home(tester, width, scale);
        expect(tester.takeException(), isNull);
        for (final title in _titles) {
          final f = find.text(title);
          expect(f, findsOneWidget);
          expect(wordsAreWhole(tester, f), isTrue, reason: title);
          final size = effectiveTextSize(
            tester,
            f,
            baseSize: _titleSize,
            scale: scale,
          );
          // ignore: avoid_print
          print('ELE122 $width x$scale "$title" effective $size px');
          expect(size, greaterThanOrEqualTo(_titleSize * scale - 0.01));
        }
        for (final subtitle in ['Guided analysis', 'Coming soon']) {
          // ELE-126: the subtitle is dropped when it does not fit.
          if (find.text(subtitle).evaluate().isEmpty) continue;
          final size = effectiveTextSize(
            tester,
            find.text(subtitle),
            baseSize: _subtitleSize,
            scale: scale,
          );
          expect(size, lessThan(_titleSize * scale));
        }
      });
    }
  }

  testWidgets('393 x1.0: titles stay on one line', (tester) async {
    await _home(tester, 393, 1.0);
    for (final title in _titles) {
      expect(
        lineCount(tester.renderObject<RenderParagraph>(find.text(title))),
        1,
        reason: title,
      );
    }
  });
}

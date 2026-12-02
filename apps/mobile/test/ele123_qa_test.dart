import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/effective_text_size.dart';
import 'helpers/fake_app_services.dart';

/// ELE-123 QA: trend card header. At 393 x1.0 the Sperm pill drops below the
/// value, right-aligned, the pH card keeps its pill beside the value. Other
/// widths and large text: no overflow, whole title words, full type size.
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

double _glyphRight(WidgetTester tester, String text) {
  final f = find.text(text);
  final box = tester.getRect(f);
  final p = tester.renderObject<RenderParagraph>(f);
  final boxes = p.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: text.length),
  );
  return box.left + boxes.map((b) => b.right).reduce((a, b) => a > b ? a : b);
}

void main() {
  setUpAll(loadBundledFonts);

  testWidgets('393 x1.0: Sperm pill below the value, right-aligned', (
    tester,
  ) async {
    await _home(tester, 393, 1.0);
    final value = tester.getRect(find.text('34 M/mL'));
    final pill = tester.getRect(find.text('Optimal'));
    expect(pill.top, greaterThanOrEqualTo(value.bottom - 0.5));
    expect(pill.center.dx, greaterThan(value.center.dx - 0.5));
    final title = tester.getRect(find.text('Sperm Concentration'));
    expect(title.top, lessThan(value.bottom));
    // The pill's right edge is not past the value's right edge by more than
    // the pill's own padding.
    expect(pill.right, lessThanOrEqualTo(value.right + 0.5));
  });

  testWidgets('393 x1.0: pH pill stays beside the value (unchanged)', (
    tester,
  ) async {
    await _home(tester, 393, 1.0);
    final value = tester.getRect(find.text('7.4').first);
    final pill = tester.getRect(find.text('Normal').first);
    expect((pill.center.dy - value.center.dy).abs(), lessThan(3));
    expect(pill.left, greaterThan(value.right));
  });

  for (final (width, scale) in [
    (320.0, 1.0),
    (360.0, 1.0),
    (375.0, 1.0),
    (393.0, 1.0),
    (412.0, 1.0),
    (430.0, 1.0),
    (320.0, 1.5),
    (393.0, 1.5),
  ]) {
    testWidgets('$width x$scale: no overflow, whole title words, full size', (
      tester,
    ) async {
      await _home(tester, width, scale);
      expect(tester.takeException(), isNull);
      for (final (title, value) in [
        ('pH Level Trend', '7.4'),
        ('Sperm Concentration', '34 M/mL'),
      ]) {
        final f = find.text(title);
        expect(wordsAreWhole(tester, f), isTrue, reason: title);
        expect(
          effectiveTextSize(tester, f, baseSize: 15, scale: scale),
          greaterThanOrEqualTo(15 * scale - 0.01),
          reason: title,
        );
        final t = tester.getRect(f);
        final glyphRight = _glyphRight(tester, title);
        final v = tester.getRect(find.text(value).first);
        final p = tester.renderObject<RenderParagraph>(f);
        final lines = p
            .getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: title.length),
            )
            .length;
        // ignore: avoid_print
        print(
          'ELE123 $width x$scale "$title" lines $lines '
          'gap ${v.left - glyphRight} value below title ${v.top >= t.bottom - 0.5}',
        );
        // The title never runs into the value.
        final sameRow = v.top < t.bottom - 0.5;
        if (sameRow) expect(glyphRight, lessThanOrEqualTo(v.left + 0.01));
        // A one-line title that shares its row with the value keeps 30 px.
        if (sameRow && lines == 1 && scale == 1.0 && width >= 393) {
          expect(
            v.left - glyphRight,
            greaterThanOrEqualTo(29.9),
            reason: title,
          );
        }
      }
    });
  }
}

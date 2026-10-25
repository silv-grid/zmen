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

/// ELE-120: a trend card title wraps between words at its natural size. No
/// word is split, and the large-text user never sees a title smaller than the
/// 15 px the default user sees at 393. When a single word cannot fit beside
/// the value, the value moves below the title.
const _titleSize = 15.0;
const _titles = ['pH Level Trend', 'Sperm Concentration'];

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
      testWidgets('$width x$scale: words whole, title at full size, clear of '
          'the value', (tester) async {
        await _home(tester, width, scale);
        for (final title in _titles) {
          final f = find.text(title);
          expect(f, findsOneWidget);
          expect(wordsAreWhole(tester, f), isTrue, reason: title);
          expect(
            lineCount(tester.renderObject<RenderParagraph>(f)),
            lessThanOrEqualTo(2),
            reason: title,
          );
          final size = effectiveTextSize(
            tester,
            f,
            baseSize: _titleSize,
            scale: scale,
          );
          // ignore: avoid_print
          print('ELE120 $width x$scale "$title" effective $size px');
          expect(size, greaterThanOrEqualTo(_titleSize * scale - 0.01));
        }
        final title = tester.getRect(find.text('Sperm Concentration'));
        final value = tester.getRect(find.text('34 M/mL'));
        final apart = title.right <= value.left || title.bottom <= value.top;
        expect(apart, isTrue, reason: 'title $title overlaps value $value');
        expect(value.right, lessThanOrEqualTo(width));
      });
    }
  }

  testWidgets('393 x1.0: titles on one line, hugging the dot, value beside', (
    tester,
  ) async {
    await _home(tester, 393, 1.0);
    for (final title in _titles) {
      expect(
        lineCount(tester.renderObject<RenderParagraph>(find.text(title))),
        1,
        reason: title,
      );
    }
    final ph = tester.getRect(find.text('pH Level Trend'));
    final value = tester.getRect(find.text('7.4').first);
    expect(value.left, greaterThanOrEqualTo(ph.right));
    expect(value.center.dy, closeTo(ph.center.dy, 2));
  });
}

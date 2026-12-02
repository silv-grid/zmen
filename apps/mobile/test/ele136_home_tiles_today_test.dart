import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/fake_app_services.dart';
import 'helpers/text_lines.dart';

/// ELE-136 (user decision 2026-10-26): the Test Now / Buy Testing Kit tiles
/// are about 60 px tall at 393 x1.0 (more top and bottom padding), and
/// "Today" under Last Check is 40 px while the N-days numeral stays 64.
Future<void> _home(
  WidgetTester tester, {
  double width = 393,
  double height = 2400,
  double scale = 1.0,
  DateTime? lastCheck,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final entry = HistoryEntry(
    id: 'a',
    title: 'Assessment',
    result: 'Normal',
    resultBadge: 'normal',
    sourceId: 'a',
    createdAt: lastCheck ?? DateTime(2026, 10, 1, 8),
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

Finder _tileFinder(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(Material)).first;

Rect _tile(WidgetTester tester, String title) =>
    tester.getRect(_tileFinder(title));

void main() {
  setUpAll(loadBundledFonts);

  group('tiles', () {
    testWidgets('about 60 px tall at 393 x1.0 with both subtitles', (
      tester,
    ) async {
      await _home(tester);
      for (final (title, sub) in const [
        ('Test Now', 'Guided analysis'),
        ('Buy Testing Kit', 'Coming soon'),
      ]) {
        expect(_tile(tester, title).height, closeTo(60, 1.5), reason: title);
        expect(find.text(sub), findsOneWidget);
      }
    });

    testWidgets('the extra height is padding: 13 px above and below the text', (
      tester,
    ) async {
      await _home(tester);
      final tile = _tile(tester, 'Test Now');
      final title = tester.getRect(find.text('Test Now'));
      final sub = tester.getRect(find.text('Guided analysis'));
      expect(title.top - tile.top, closeTo(13, 0.5));
      expect(tile.bottom - sub.bottom, closeTo(13, 0.5));
    });

    for (final width in const [393.0, 360.0, 320.0]) {
      for (final scale in const [1.0, 1.5, 2.0]) {
        testWidgets('at least 48 px and the text unshrunk at $width x$scale', (
          tester,
        ) async {
          await _home(tester, width: width, scale: scale);
          expect(tester.takeException(), isNull);
          for (final title in const ['Test Now', 'Buy Testing Kit']) {
            expect(
              _tile(tester, title).height,
              greaterThanOrEqualTo(48),
              reason: title,
            );
            final paragraph = tester.renderObject<RenderParagraph>(
              find.text(title),
            );
            expect(paragraph.textScaler.scale(1), scale, reason: title);
          }
        });
      }
    }
  });

  group('last check', () {
    testWidgets('"Today" is 40 px in the display family and weight', (
      tester,
    ) async {
      await _home(tester);
      final today = tester.widget<Text>(find.text('Today').last);
      expect(today.style!.fontSize, 40);
      expect(today.style!.fontFamily, AppTypography.display.fontFamily);
      expect(today.style!.fontWeight, AppTypography.display.fontWeight);
    });

    testWidgets('the N-days numeral stays 64 px', (tester) async {
      await _home(tester, lastCheck: DateTime(2026, 9, 27, 8));
      final numeral = tester.widget<Text>(find.text('4'));
      expect(numeral.style!.fontSize, 64);
    });

    for (final (width, height) in const [(393.0, 852.0), (320.0, 700.0)]) {
      for (final scale in const [1.0, 1.5, 2.0]) {
        testWidgets('"Today" stays on one line at $width x$scale', (
          tester,
        ) async {
          await _home(tester, width: width, height: height, scale: scale);
          final today = find.text('Today').last;
          expect(lineCount(tester.renderObject<RenderParagraph>(today)), 1);
          expect(tester.getRect(today).right, lessThanOrEqualTo(width));
        });
      }
    }
  });
}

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

/// ELE-126: the Home action tiles are compact like ui/main/Home.png. The icon
/// stays beside the text on every phone. When the text does not fit, the
/// subtitle goes first, then the title wraps between words. Text never shrinks.
///
/// Home.png is 402 px wide and its Test Now tile is 52 px tall (rows 359..410),
/// 50.8 px at 393. ELE-136 (user decision) made the tiles about 60 px.
const _pngTileHeight = 60.0;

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

Finder _tileFinder(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(Material)).first;

Rect _tile(WidgetTester tester, String title) =>
    tester.getRect(_tileFinder(title));

Rect _icon(WidgetTester tester, String title) => tester.getRect(
  find.descendant(of: _tileFinder(title), matching: find.byType(Icon)).first,
);

const _tiles = [
  ('Test Now', 'Guided analysis'),
  ('Buy Testing Kit', 'Coming soon'),
];

void main() {
  setUpAll(loadBundledFonts);

  testWidgets('393 x1.0: tile height matches Home.png', (tester) async {
    await _home(tester, 393, 1.0);
    final a = _tile(tester, 'Test Now');
    // ignore: avoid_print
    print('ELE126 393 x1.0 Test Now ${a.size}, target $_pngTileHeight');
    expect(a.height, closeTo(_pngTileHeight, 1.5));
    expect(a.height, greaterThanOrEqualTo(48));
    expect(
      _tile(tester, 'Buy Testing Kit').height,
      closeTo(_pngTileHeight, 1.5),
    );
  });

  for (final width in [320.0, 360.0, 393.0]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('$width x$scale: icon beside the title, text whole', (
        tester,
      ) async {
        await _home(tester, width, scale);
        expect(tester.takeException(), isNull);
        for (final (title, sub) in _tiles) {
          final tile = _tile(tester, title);
          expect(tile.height, greaterThanOrEqualTo(48), reason: title);
          expect(tile.width, greaterThanOrEqualTo(48), reason: title);
          final icon = _icon(tester, title);
          final t = find.text(title);
          expect(icon.right, lessThanOrEqualTo(tester.getRect(t).left + 0.5));
          // Icon vertically inside the tile, level with the text, not above.
          expect(
            icon.bottom,
            greaterThan(tester.getRect(t).top),
            reason: title,
          );
          expect(wordsAreWhole(tester, t), isTrue, reason: title);
          expect(
            effectiveTextSize(tester, t, baseSize: 15, scale: scale),
            greaterThanOrEqualTo(15 * scale - 0.01),
          );
          expect(tile.contains(tester.getRect(t).bottomRight), isTrue);
          final s = find.text(sub);
          if (s.evaluate().isNotEmpty) {
            // Subtitle only survives when the title is a single line.
            expect(
              lineCount(tester.renderObject<RenderParagraph>(t)),
              1,
              reason: '$title keeps its subtitle only on one line',
            );
            expect(
              lineCount(tester.renderObject<RenderParagraph>(s)),
              1,
              reason: sub,
            );
            expect(wordsAreWhole(tester, s), isTrue, reason: sub);
            expect(
              effectiveTextSize(tester, s, baseSize: 11, scale: scale),
              greaterThanOrEqualTo(11 * scale - 0.01),
            );
          }
        }
      });
    }
  }

  testWidgets('393 x1.0: both titles and subtitles shown on one line', (
    tester,
  ) async {
    await _home(tester, 393, 1.0);
    for (final (title, sub) in _tiles) {
      expect(find.text(sub), findsOneWidget);
      expect(
        lineCount(tester.renderObject<RenderParagraph>(find.text(title))),
        1,
      );
    }
  });

  testWidgets('393 x1.5: subtitle dropped before the title wraps', (
    tester,
  ) async {
    await _home(tester, 393, 1.5);
    expect(find.text('Guided analysis'), findsNothing);
    expect(
      lineCount(tester.renderObject<RenderParagraph>(find.text('Test Now'))),
      1,
    );
    final a = _tile(tester, 'Test Now');
    expect(a.height, lessThan(_pngTileHeight * 1.5));
    expect(a.height, greaterThanOrEqualTo(48));
  });

  testWidgets('320 x1.5: icon beside text, subtitle gone, title wraps', (
    tester,
  ) async {
    await _home(tester, 320, 1.5);
    for (final (title, sub) in _tiles) {
      expect(find.text(sub), findsNothing, reason: sub);
      final icon = _icon(tester, title);
      final t = tester.getRect(find.text(title));
      expect(icon.right, lessThanOrEqualTo(t.left + 0.5), reason: title);
      expect(icon.center.dy, greaterThan(t.top), reason: title);
      expect(icon.center.dy, lessThan(t.bottom), reason: title);
    }
    expect(
      lineCount(
        tester.renderObject<RenderParagraph>(find.text('Buy Testing Kit')),
      ),
      greaterThan(1),
    );
  });

  // F-15: at x2.0 "Testing" is wider than the room beside the icon in a
  // half-width tile, so the tiles stack and each takes the full width.
  for (final width in [320.0, 360.0]) {
    testWidgets('$width x2.0: tiles stack when a word cannot fit', (
      tester,
    ) async {
      await _home(tester, width, 2.0);
      final a = _tile(tester, 'Test Now');
      final b = _tile(tester, 'Buy Testing Kit');
      expect(a.width, closeTo(width - 2 * AppSpacing.pageGutter, 0.5));
      expect(b.width, closeTo(a.width, 0.5));
      expect(b.top, closeTo(a.bottom + AppSpacing.sm, 0.5));
    });
  }

  testWidgets('tiles do not grow to match each other', (tester) async {
    await _home(tester, 320, 1.5);
    final a = _tile(tester, 'Test Now');
    final b = _tile(tester, 'Buy Testing Kit');
    expect(b.height, greaterThan(a.height + 1));
    expect(a.top, closeTo(b.top, 0.5));
  });
}

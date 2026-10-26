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

/// ELE-126 QA: Home Test Now / Buy Testing Kit tiles (DESIGN.md D13). The
/// icon is always beside the title and level with it; the tiles do not grow to
/// match each other; the subtitle goes only when the text does not fit, and
/// before the title wraps; the title wraps between words; text never shrinks;
/// every tile keeps a 48 px tap target. Home.png: 52 px of 402 -> 50.8 at 393.
// ELE-136 (user decision): about 60 px, taller than Home.png's 50.8 px.
const _pngTileHeight = 60.0;

const _tiles = [
  ('Test Now', 'Guided analysis'),
  ('Buy Testing Kit', 'Coming soon'),
];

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

/// Width of [text] on one line in [style] at [scale], with the theme's
/// ambient style under it.
double _oneLine(WidgetTester tester, Finder like, String text, double scale) {
  final p = tester.renderObject<RenderParagraph>(like);
  final painter = TextPainter(
    text: TextSpan(text: text, style: p.text.style),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.linear(scale),
    maxLines: 1,
  )..layout();
  final w = painter.width;
  painter.dispose();
  return w;
}

void main() {
  setUpAll(loadBundledFonts);

  for (final width in [320.0, 360.0, 393.0, 412.0]) {
    for (final scale in [1.0, 1.15, 1.3, 1.5]) {
      testWidgets('${width.toInt()} x$scale: icon beside and level, whole '
          'words, full size, 48 px target, inside the tile', (tester) async {
        await _home(tester, width, scale);
        expect(tester.takeException(), isNull);
        final heights = <double>[];
        for (final (title, sub) in _tiles) {
          final tile = _tile(tester, title);
          heights.add(tile.height);
          final icon = _icon(tester, title);
          final t = find.text(title);
          final tr = tester.getRect(t);
          final why = '$title at $width x$scale';

          expect(tile.height, greaterThanOrEqualTo(48), reason: why);
          expect(tile.width, greaterThanOrEqualTo(48), reason: why);
          // Beside, never above.
          expect(icon.right, lessThanOrEqualTo(tr.left + 0.5), reason: why);
          final s = find.text(sub);
          final textBlock = s.evaluate().isEmpty
              ? tr
              : tr.expandToInclude(tester.getRect(s));
          // Level with the text block: centres within 2 px.
          expect(
            icon.center.dy,
            closeTo(textBlock.center.dy, 2),
            reason: '$why icon not level with the text',
          );
          expect(tile.contains(icon.topLeft), isTrue, reason: why);
          expect(tile.contains(icon.bottomRight), isTrue, reason: why);
          expect(tile.contains(tr.topLeft), isTrue, reason: why);
          expect(tile.contains(tr.bottomRight), isTrue, reason: why);

          expect(wordsAreWhole(tester, t), isTrue, reason: why);
          expect(
            effectiveTextSize(tester, t, baseSize: 15, scale: scale),
            greaterThanOrEqualTo(15 * scale - 0.01),
            reason: why,
          );
          final titleLines = lineCount(tester.renderObject(t));

          // Subtitle: shown on one line, or dropped only because it or the
          // title does not fit on one line beside the icon.
          final room = tile.width - 2 * AppSpacing.xs - 24 - AppSpacing.xxs;
          if (s.evaluate().isNotEmpty) {
            expect(titleLines, 1, reason: '$why subtitle kept, title wrapped');
            expect(lineCount(tester.renderObject(s)), 1, reason: why);
            expect(wordsAreWhole(tester, s), isTrue, reason: why);
            expect(
              effectiveTextSize(tester, s, baseSize: 11, scale: scale),
              greaterThanOrEqualTo(11 * scale - 0.01),
              reason: why,
            );
            final sr = tester.getRect(s);
            expect(sr.top, greaterThanOrEqualTo(tr.bottom - 0.5), reason: why);
            expect(tile.contains(sr.bottomRight), isTrue, reason: why);
          } else {
            final titleWidth = _oneLine(tester, t, title, scale);
            final titleFits = titleWidth <= room;
            // The subtitle as the tile would draw it: the 11 px caption over
            // the tile's ambient text style.
            final subPainter = TextPainter(
              text: TextSpan(
                text: sub,
                style: DefaultTextStyle.of(
                  tester.element(t),
                ).style.merge(AppTypography.caption.copyWith(fontSize: 11)),
              ),
              textDirection: TextDirection.ltr,
              textScaler: TextScaler.linear(scale),
              maxLines: 1,
            )..layout();
            final subWidth = subPainter.width;
            final subFits = subWidth <= room;
            subPainter.dispose();
            expect(
              titleFits && subFits,
              isFalse,
              reason:
                  '$why subtitle dropped although both fit in $room '
                  '(title $titleWidth, subtitle $subWidth)',
            );
          }
        }
        // Same top, and tiles are not stretched to a shared height when the
        // contents differ.
        expect(
          _tile(tester, 'Test Now').top,
          closeTo(_tile(tester, 'Buy Testing Kit').top, 0.5),
        );
        for (final (title, _) in _tiles) {
          final tile = _tile(tester, title);
          final content = find.descendant(
            of: _tileFinder(title),
            matching: find.byType(Row),
          );
          final rowHeight = tester.getSize(content.first).height;
          // Tile = its own content (or the 48 px floor) + 13 px padding each
          // side (ELE-136), never stretched by the neighbour.
          expect(
            tile.height,
            closeTo((rowHeight < 22 ? 22 : rowHeight) + 2 * 13, 0.6),
            reason: '$title at $width x$scale sized by its neighbour',
          );
        }
      });
    }
  }

  testWidgets('393 x1.0: about 60 px (ELE-136), both subtitles', (
    tester,
  ) async {
    await _home(tester, 393, 1.0);
    for (final (title, sub) in _tiles) {
      expect(
        _tile(tester, title).height,
        closeTo(_pngTileHeight, 1.5),
        reason: title,
      );
      expect(find.text(sub), findsOneWidget, reason: sub);
    }
    // Side by side, 12 px apart, filling the gutters.
    final a = _tile(tester, 'Test Now');
    final b = _tile(tester, 'Buy Testing Kit');
    expect(b.left - a.right, closeTo(AppSpacing.sm, 0.5));
    expect(a.left, closeTo(AppSpacing.pageGutter, 0.5));
    expect(b.right, closeTo(393 - AppSpacing.pageGutter, 0.5));
    expect(a.width, closeTo(b.width, 0.5));
  });

  // Android allows up to 200% font size. D13: text never breaks inside a word
  // on any phone. Found by QA: "Testing" splits at x2.0 beside the icon.
  for (final width in [320.0, 360.0, 393.0, 412.0]) {
    testWidgets('${width.toInt()} x2.0: titles break only between words', (
      tester,
    ) async {
      await _home(tester, width, 2.0);
      expect(tester.takeException(), isNull);
      for (final (title, _) in _tiles) {
        final icon = _icon(tester, title);
        final t = find.text(title);
        expect(
          icon.right,
          lessThanOrEqualTo(tester.getRect(t).left + 0.5),
          reason: title,
        );
        expect(wordsAreWhole(tester, t), isTrue, reason: '$title at x2.0');
        expect(
          effectiveTextSize(tester, t, baseSize: 15, scale: 2.0),
          greaterThanOrEqualTo(30 - 0.01),
        );
      }
    });
  }

  testWidgets('Test Now stays tappable without its subtitle (393 x1.5)', (
    tester,
  ) async {
    await _home(tester, 393, 1.5);
    expect(find.text('Guided analysis'), findsNothing);
    final ink = tester.widget<InkWell>(
      find.descendant(
        of: _tileFinder('Test Now'),
        matching: find.byType(InkWell),
      ),
    );
    expect(ink.onTap, isNotNull);
    final buy = tester.widget<InkWell>(
      find.descendant(
        of: _tileFinder('Buy Testing Kit'),
        matching: find.byType(InkWell),
      ),
    );
    expect(buy.onTap, isNull);
  });

  group('ELE-126 QA: stack rule (F-15)', _stackRule);
}

/// F-15 re-verify: the tiles stack exactly when a title word is wider than the
/// room beside the icon in a half-width tile, measured here on its own from
/// the drawn title style. Stacked or not: whole words, full size, 48 px
/// target, icon beside and level, text inside the tile, and a dropped subtitle
/// only when the title or subtitle does not fit on one line.
void _stackRule() {
  for (final width in [320.0, 360.0, 393.0, 412.0]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('${width.toInt()} x$scale: stacked only when a title word '
          'cannot fit beside the icon in half width', (tester) async {
        await _home(tester, width, scale);
        expect(tester.takeException(), isNull);
        final content = width - 2 * AppSpacing.pageGutter;
        final half = (content - AppSpacing.sm) / 2;
        double roomIn(double tileWidth) =>
            tileWidth - 2 * AppSpacing.xs - 24 - AppSpacing.xxs;
        final halfRoom = roomIn(half);
        final wordsFit = _tiles.every(
          (tile) => tile.$1
              .split(' ')
              .every(
                (w) =>
                    _oneLine(tester, find.text(tile.$1), w, scale) <= halfRoom,
              ),
        );
        final a = _tile(tester, 'Test Now');
        final b = _tile(tester, 'Buy Testing Kit');
        final why = '${width.toInt()} x$scale (word fits half: $wordsFit)';
        if (wordsFit) {
          expect(a.top, closeTo(b.top, 0.5), reason: '$why not side by side');
          expect(a.width, closeTo(half, 0.5), reason: why);
          expect(b.left - a.right, closeTo(AppSpacing.sm, 0.5), reason: why);
        } else {
          expect(a.width, closeTo(content, 0.5), reason: '$why not stacked');
          expect(b.width, closeTo(content, 0.5), reason: why);
          expect(b.top, closeTo(a.bottom + AppSpacing.sm, 0.5), reason: why);
        }
        for (final (title, sub) in _tiles) {
          final tile = _tile(tester, title);
          final icon = _icon(tester, title);
          final t = find.text(title);
          final tr = tester.getRect(t);
          final s = find.text(sub);
          final w = '$title $why';
          expect(tile.height, greaterThanOrEqualTo(48), reason: w);
          expect(tile.width, greaterThanOrEqualTo(48), reason: w);
          expect(icon.right, lessThanOrEqualTo(tr.left + 0.5), reason: w);
          final block = s.evaluate().isEmpty
              ? tr
              : tr.expandToInclude(tester.getRect(s));
          expect(icon.center.dy, closeTo(block.center.dy, 2), reason: w);
          expect(tile.contains(tr.topLeft), isTrue, reason: w);
          expect(tile.contains(tr.bottomRight), isTrue, reason: w);
          expect(wordsAreWhole(tester, t), isTrue, reason: w);
          expect(
            effectiveTextSize(tester, t, baseSize: 15, scale: scale),
            greaterThanOrEqualTo(15 * scale - 0.01),
            reason: w,
          );
          final room = roomIn(tile.width);
          final titleFits = _oneLine(tester, t, title, scale) <= room;
          if (s.evaluate().isNotEmpty) {
            expect(wordsAreWhole(tester, s), isTrue, reason: w);
            expect(lineCount(tester.renderObject(s)), 1, reason: w);
            final sr = tester.getRect(s);
            expect(tile.contains(sr.bottomRight), isTrue, reason: w);
          } else {
            final p = TextPainter(
              text: TextSpan(
                text: sub,
                style: DefaultTextStyle.of(
                  tester.element(t),
                ).style.merge(AppTypography.caption.copyWith(fontSize: 11)),
              ),
              textDirection: TextDirection.ltr,
              textScaler: TextScaler.linear(scale),
              maxLines: 1,
            )..layout();
            final subFits = p.width <= room;
            p.dispose();
            expect(
              titleFits && subFits,
              isFalse,
              reason: '$w subtitle dropped although both fit in $room',
            );
          }
        }
      });
    }
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/test/presentation/start_test_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/effective_text_size.dart';
import 'helpers/fake_app_services.dart';
import 'helpers/text_lines.dart';

/// ELE-122 QA: Home action tiles. At 393 x1.0 the icon sits beside a one-line
/// title; titles stay inside; Test Now stays tappable and Buy Testing Kit stays
/// inert; tap target >= 48 px. ELE-126 supersedes the stacking and the shared
/// tile height: the icon stays beside the text and tiles size to their content.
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

Rect _tile(WidgetTester tester, String title) => tester.getRect(
  find.ancestor(of: find.text(title), matching: find.byType(Material)).first,
);

Rect _icon(WidgetTester tester, String title) {
  final tile = find
      .ancestor(of: find.text(title), matching: find.byType(Material))
      .first;
  return tester.getRect(
    find.descendant(of: tile, matching: find.byType(Icon)).first,
  );
}

void main() {
  setUpAll(loadBundledFonts);

  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('$width x$scale: tiles hold their texts', (tester) async {
        await _home(tester, width, scale);
        expect(tester.takeException(), isNull);
        final a = _tile(tester, 'Test Now');
        final b = _tile(tester, 'Buy Testing Kit');
        // ELE-126 F-15: at 320 x2.0 "Testing" cannot fit beside the icon in a
        // half-width tile, so the tiles stack instead of breaking the word.
        if (width == 320 && scale == 2.0) {
          expect(b.top, closeTo(a.bottom + AppSpacing.sm, 0.5));
          expect(a.width, closeTo(width - 2 * AppSpacing.pageGutter, 0.5));
        } else {
          expect(a.top, closeTo(b.top, 0.5));
          expect(a.right, lessThan(b.left));
        }
        expect(a.height, greaterThanOrEqualTo(48));
        expect(a.width, greaterThanOrEqualTo(48));
        expect(b.right, lessThanOrEqualTo(width + 0.01));
        for (final (title, sub, tile) in [
          ('Test Now', 'Guided analysis', a),
          ('Buy Testing Kit', 'Coming soon', b),
        ]) {
          for (final t in [title, sub]) {
            // ELE-126: the subtitle is dropped when it does not fit.
            if (find.text(t).evaluate().isEmpty) continue;
            final r = tester.getRect(find.text(t));
            expect(tile.contains(r.topLeft), isTrue, reason: t);
            expect(tile.contains(r.bottomRight), isTrue, reason: t);
          }
          expect(
            wordsAreWhole(tester, find.text(title)),
            isTrue,
            reason: title,
          );
          // Title above its subtitle (when shown), both whole words.
          if (find.text(sub).evaluate().isNotEmpty) {
            expect(
              tester.getRect(find.text(title)).bottom,
              lessThanOrEqualTo(tester.getRect(find.text(sub)).top + 0.5),
            );
            expect(wordsAreWhole(tester, find.text(sub)), isTrue, reason: sub);
          }
        }
      });
    }
  }

  testWidgets('393 x1.0: icon beside the title, titles on one line', (
    tester,
  ) async {
    await _home(tester, 393, 1.0);
    for (final t in ['Test Now', 'Buy Testing Kit']) {
      final icon = _icon(tester, t);
      final title = tester.getRect(find.text(t));
      expect(icon.right, lessThanOrEqualTo(title.left + 0.5), reason: t);
      expect(lineCount(tester.renderObject<RenderParagraph>(find.text(t))), 1);
      expect(
        effectiveTextSize(tester, find.text(t), baseSize: 15, scale: 1.0),
        closeTo(15, 0.01),
      );
    }
  });

  testWidgets('320 x1.5: icon stays beside the title (ELE-126)', (
    tester,
  ) async {
    await _home(tester, 320, 1.5);
    for (final t in ['Test Now', 'Buy Testing Kit']) {
      final icon = _icon(tester, t);
      final title = tester.getRect(find.text(t));
      expect(icon.right, lessThanOrEqualTo(title.left + 0.5), reason: t);
    }
  });

  testWidgets('Buy Testing Kit stays inert, Test Now opens the test', (
    tester,
  ) async {
    await _home(tester, 320, 1.5);
    await tester.tapAt(_tile(tester, 'Buy Testing Kit').center);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(StartTestPage), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    await tester.tapAt(_tile(tester, 'Test Now').center);
    await tester.pumpAndSettle();
    expect(find.byType(StartTestPage), findsOneWidget);
  });
}

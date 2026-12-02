import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/fake_app_services.dart';
import 'helpers/sdk_fonts.dart';

/// ELE-57 QA gap: the a11y harness renders History with data and empty, never
/// after a load error. The error card and its Retry button are checked at text
/// scale 1.0 and 1.3 on both sizes.

const _sizes = <Size>[Size(360, 640), Size(412, 915)];
const _scales = <double>[1.0, 1.3];

Future<void> _pump(
  WidgetTester tester,
  Widget page,
  Size size,
  double scale,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearAllTestValues();
  });
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: page,
      debugShowCheckedModeBanner: false,
    ),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

List<String> _truncated(WidgetTester tester) {
  final cut = <String>[];
  void visit(RenderObject node) {
    if (node is RenderParagraph && node.didExceedMaxLines) {
      cut.add(node.text.toPlainText());
    }
    node.visitChildren(visit);
  }

  visit(tester.binding.renderViews.first);
  return cut;
}

void main() {
  setUpAll(() async {
    await loadBundledFonts();
    await loadSdkFonts();
  });

  // The harness only checks that TODAY is one line tall. With softWrap off,
  // text wider than its cell stays one line and spills over the neighbours, so
  // the width has to fit as well.
  for (final size in _sizes) {
    for (final scale in _scales) {
      testWidgets(
        'week strip TODAY fits its cell, ${size.width.toInt()} @ $scale',
        (tester) async {
          await _pump(
            tester,
            HomePage(
              historyStream: () => Stream.value(const <HistoryEntry>[]),
              fillMetrics: (e) async => e,
              userName: 'Marcus',
              clock: () => DateTime(2026, 10, 1, 9, 30),
              onOpenCare: () {},
            ),
            size,
            scale,
          );
          final today = find.text('TODAY');
          final rect = tester.getRect(today);
          expect(rect.height, lessThan(24));
          // What is on screen, after any FittedBox transform: the label must
          // stay inside its day column. Columns are evenly spaced, so the
          // distance between two neighbouring day numbers is the column width.
          final previous = tester.getCenter(find.text('30')).dx;
          final current = tester.getCenter(find.text('1')).dx;
          final column = current - previous;
          expect(column, greaterThan(20));
          expect(
            rect.left,
            greaterThanOrEqualTo(current - column / 2 - 0.5),
            reason: 'TODAY spills over the previous day',
          );
          expect(
            rect.right,
            lessThanOrEqualTo(current + column / 2 + 0.5),
            reason: 'TODAY spills over the next day',
          );
          // The paragraph box is clamped to its cell when nothing scales it, so
          // its rect hides the spill. Paint extent = the text's own width, at
          // the on-screen scale.
          final paragraph = tester.renderObject<RenderParagraph>(today);
          final onScreenScale = rect.width / paragraph.size.width;
          final painted =
              paragraph.getMaxIntrinsicWidth(double.infinity) * onScreenScale;
          expect(
            rect.left + painted,
            lessThanOrEqualTo(current + column / 2 + 0.5),
            reason: 'TODAY is painted wider than its cell',
          );
        },
      );
    }
  }

  for (final size in _sizes) {
    for (final scale in _scales) {
      final where = '${size.width.toInt()}x${size.height.toInt()} @ $scale';

      testWidgets('history error state fits and Retry is a target ($where)', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _pump(
          tester,
          HistoryPage(
            historyStream: () => Stream<List<HistoryEntry>>.error('boom'),
            fillMetrics: (e) async => e,
            clock: () => DateTime(2026, 10, 1, 9, 30),
          ),
          size,
          scale,
        );
        expect(find.text('Retry'), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(_truncated(tester), isEmpty);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    }
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/bottom_nav.dart';

import 'helpers/bundled_fonts.dart';

/// ELE-121 QA: tabs are equal while every label fits, otherwise they share the
/// row; every tab and the FAB stay at least 48 px wide and tall, the FAB stays
/// centred (within 1 px), each tab still reports its own index.
const _labels = ['Home', 'History', 'Care', 'Settings'];

Future<List<int>> _nav(
  WidgetTester tester,
  double width,
  double scale, {
  List<int>? taps,
  List<int>? fab,
}) async {
  tester.view.physicalSize = Size(width, 700);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final tapped = taps ?? <int>[];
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
        bottomNavigationBar: BottomNav(
          currentIndex: 1,
          onTabSelected: tapped.add,
          onTestPressed: () => (fab ?? <int>[]).add(1),
        ),
      ),
    ),
  );
  return tapped;
}

Rect _tabRect(WidgetTester tester, String label) => tester.getRect(
  find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first,
);

void main() {
  setUpAll(loadBundledFonts);

  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('$width x$scale: tabs >= 48 px, FAB centred, no overflow', (
        tester,
      ) async {
        await _nav(tester, width, scale);
        expect(tester.takeException(), isNull);
        final rects = [for (final l in _labels) _tabRect(tester, l)];
        for (var i = 0; i < rects.length; i++) {
          expect(rects[i].width, greaterThanOrEqualTo(48), reason: _labels[i]);
          expect(rects[i].height, greaterThanOrEqualTo(48), reason: _labels[i]);
          expect(rects[i].left, greaterThanOrEqualTo(-0.01));
          expect(rects[i].right, lessThanOrEqualTo(width + 0.01));
        }
        for (var i = 0; i < rects.length; i++) {
          final label = tester.getRect(find.text(_labels[i]));
          expect(label.left, greaterThanOrEqualTo(rects[i].left - 0.01));
          expect(label.right, lessThanOrEqualTo(rects[i].right + 0.01));
        }
        // Order left to right, none overlapping the FAB.
        final fab = tester.getRect(
          find.byKey(const ValueKey('bottom-nav-fab')),
        );
        expect(fab.width, greaterThanOrEqualTo(48));
        expect(fab.height, greaterThanOrEqualTo(48));
        expect((fab.center.dx - width / 2).abs(), lessThan(1.0));
        expect(rects[1].right, lessThanOrEqualTo(fab.left + 0.01));
        expect(rects[2].left, greaterThanOrEqualTo(fab.right - 0.01));
        for (var i = 1; i < rects.length; i++) {
          expect(
            rects[i].left,
            greaterThanOrEqualTo(rects[i - 1].right - 0.01),
          );
        }
        // Tabs are tall as the bar.
        final bar = tester.getRect(
          find.byKey(const ValueKey('bottom-nav-bar')),
        );
        expect(rects[0].height, closeTo(bar.height - 0.5, 1.0));
      });

      testWidgets('$width x$scale: each tab and the FAB are tappable', (
        tester,
      ) async {
        final fab = <int>[];
        final taps = await _nav(tester, width, scale, fab: fab);
        for (final l in _labels) {
          await tester.tapAt(_tabRect(tester, l).center);
        }
        expect(taps, [0, 1, 2, 3]);
        await tester.tap(find.byKey(const ValueKey('bottom-nav-fab')));
        expect(fab, [1]);
      });
    }
  }

  testWidgets('393 x1.0: the four tabs are equal width (unchanged layout)', (
    tester,
  ) async {
    await _nav(tester, 393, 1.0);
    final widths = [for (final l in _labels) _tabRect(tester, l).width];
    for (final w in widths) {
      expect(w, closeTo(widths.first, 0.01));
    }
  });

  testWidgets('320 x1.5: tabs share the row by label width', (tester) async {
    await _nav(tester, 320, 1.5);
    final home = _tabRect(tester, 'Home').width;
    final settings = _tabRect(tester, 'Settings').width;
    expect(settings, greaterThan(home));
  });
}

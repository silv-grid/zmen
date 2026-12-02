import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/bottom_nav.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/effective_text_size.dart';
import 'helpers/text_lines.dart';

/// ELE-121: the bottom nav fits at 320 and 393 wide with text scale 1.5, the
/// labels keep their full size and stay on one line, and the 393 x1.0 bar is
/// 64 px high as before.
const _labels = ['Home', 'History', 'Care', 'Settings'];
const _labelSize = 11.0;

Future<void> _nav(WidgetTester tester, double width, double scale) async {
  tester.view.physicalSize = Size(width, 700);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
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
          currentIndex: 0,
          onTabSelected: (_) {},
          onTestPressed: () {},
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(loadBundledFonts);

  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('$width x$scale: no overflow, labels whole at full size', (
        tester,
      ) async {
        await _nav(tester, width, scale);
        expect(tester.takeException(), isNull);
        for (final label in _labels) {
          final f = find.text(label);
          expect(wordsAreWhole(tester, f), isTrue, reason: label);
          expect(
            lineCount(tester.renderObject<RenderParagraph>(f)),
            1,
            reason: label,
          );
          final size = effectiveTextSize(
            tester,
            f,
            baseSize: _labelSize,
            scale: scale,
          );
          // ignore: avoid_print
          print('ELE121 $width x$scale "$label" effective $size px');
          expect(size, greaterThanOrEqualTo(_labelSize * scale - 0.01));
        }
      });
    }
  }

  testWidgets('393 x1.0: bar keeps its 64 px height', (tester) async {
    await _nav(tester, 393, 1.0);
    final bar = tester.getSize(find.byKey(const ValueKey('bottom-nav-bar')));
    expect(bar.height, BottomNav.barHeight);
  });
}

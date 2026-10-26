import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/effective_scale.dart';
import 'helpers/fake_app_services.dart';
import 'helpers/text_lines.dart';

/// ELE-108 (QA): the "Today" headline shrinks only when it must, and never
/// below what a default-size user sees (40 px since ELE-136, was 64).
const _displaySize = 40.0;

HistoryEntry _entry() => HistoryEntry(
  id: 'a',
  title: 'Assessment',
  result: 'Normal',
  resultBadge: 'normal',
  sourceId: 'a',
  createdAt: DateTime(2026, 10, 1, 8),
  phLevel: 7.4,
  spermConcentration: 34,
);

Future<void> _home(
  WidgetTester tester, {
  required double width,
  required double height,
  required double scale,
  DateTime? now,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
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
        historyStream: () => Stream.value([_entry()]),
        fillMetrics: (e) async => e,
        userName: 'Username',
        clock: () => now ?? DateTime(2026, 10, 1, 9),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  setUpAll(loadBundledFonts);

  testWidgets('320x700 x1.5: one line, effective size is not below 40 px', (
    tester,
  ) async {
    await _home(tester, width: 320, height: 700, scale: 1.5);
    final today = find.text('Today').last;
    expect(lineCount(tester.renderObject<RenderParagraph>(today)), 1);
    final size = effectiveSize(
      tester,
      today,
      baseSize: _displaySize,
      scale: 1.5,
    );
    // The large-text user must not see smaller text than a default user.
    expect(size, greaterThanOrEqualTo(_displaySize));
    // And the text still fits inside the screen.
    expect(tester.getRect(today).right, lessThanOrEqualTo(320));
    expect(tester.getRect(today).left, greaterThanOrEqualTo(0));
  });

  testWidgets('320x700 x1.0: natural size, no shrink', (tester) async {
    await _home(tester, width: 320, height: 700, scale: 1.0);
    expect(fitRatio(tester, find.text('Today').last), closeTo(1, 0.001));
  });

  testWidgets('393x852 x1.0: unchanged, 40 px and centred', (tester) async {
    await _home(tester, width: 393, height: 852, scale: 1.0);
    final today = find.text('Today').last;
    expect(tester.widget<Text>(today).style!.fontSize, _displaySize);
    expect(fitRatio(tester, today), closeTo(1, 0.001));
    expect(
      effectiveSize(tester, today, baseSize: _displaySize, scale: 1.0),
      _displaySize,
    );
    expect(tester.getCenter(today).dx, closeTo(393 / 2, 0.5));
  });

  testWidgets('393x852 x1.5: no shrink at the larger size either', (
    tester,
  ) async {
    await _home(tester, width: 393, height: 852, scale: 1.5);
    expect(fitRatio(tester, find.text('Today').last), closeTo(1, 0.001));
  });

  testWidgets('"N days ago" state is not wrapped in a FittedBox', (
    tester,
  ) async {
    await _home(
      tester,
      width: 393,
      height: 852,
      scale: 1.0,
      now: DateTime(2026, 10, 4, 9),
    );
    expect(find.text('Today'), findsNothing);
    final numeral = find.text('3');
    expect(numeral, findsOneWidget);
    expect(find.text('days ago'), findsOneWidget);
    expect(
      find.ancestor(of: numeral, matching: find.byType(FittedBox)),
      findsNothing,
    );
  });
}

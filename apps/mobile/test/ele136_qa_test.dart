import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/fake_app_services.dart';

/// ELE-136 (QA): Home action tiles about 60 px at 393 x1.0 (13 px above and
/// below the text, 48 px floor), "Today" at 40 px, the N-days numeral at 64.
Future<void> _home(
  WidgetTester tester, {
  double width = 393,
  double scale = 1.0,
  required DateTime lastCheck,
}) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final entry = HistoryEntry(
    id: 'q',
    title: 'Assessment',
    result: 'Normal',
    resultBadge: 'normal',
    sourceId: 'q',
    createdAt: lastCheck,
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
        clock: () => DateTime(2026, 10, 10, 9),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Rect _tile(WidgetTester tester, String title) => tester.getRect(
  find.ancestor(of: find.text(title), matching: find.byType(Material)).first,
);

final _today = DateTime(2026, 10, 10, 8);
final _fourDaysAgo = DateTime(2026, 10, 6, 8);

void main() {
  setUpAll(loadBundledFonts);

  testWidgets('393 x1.0: both tiles about 60 px with their subtitles', (
    tester,
  ) async {
    await _home(tester, lastCheck: _today);
    expect(tester.takeException(), isNull);
    for (final (title, sub) in [
      ('Test Now', 'Guided analysis'),
      ('Buy Testing Kit', 'Coming soon'),
    ]) {
      expect(find.text(sub), findsOneWidget);
      final tile = _tile(tester, title);
      expect(tile.height, inInclusiveRange(58, 62), reason: title);
      // 13 px from the tile edge to the text block.
      final top = tester.getTopLeft(find.text(title)).dy;
      final bottom = tester.getBottomLeft(find.text(sub)).dy;
      expect(top - tile.top, closeTo(13, 1.0), reason: '$title top padding');
      expect(tile.bottom - bottom, closeTo(13, 1.0), reason: '$title bottom');
    }
  });

  for (final (width, scale) in [
    (320.0, 1.0),
    (320.0, 1.5),
    (320.0, 2.0),
    (393.0, 1.5),
    (393.0, 2.0),
  ]) {
    testWidgets('$width x$scale: each tile at least 48 px, no overflow', (
      tester,
    ) async {
      await _home(tester, width: width, scale: scale, lastCheck: _today);
      expect(tester.takeException(), isNull);
      for (final title in ['Test Now', 'Buy Testing Kit']) {
        expect(_tile(tester, title).height, greaterThanOrEqualTo(48));
        expect(_tile(tester, title).right, lessThanOrEqualTo(width));
      }
    });
  }

  testWidgets('"Today" is 40 px in the display family and weight', (
    tester,
  ) async {
    await _home(tester, lastCheck: _today);
    final style = tester.widget<Text>(find.text('Today').last).style!;
    expect(style.fontSize, 40);
    expect(style.fontFamily, AppTypography.display.fontFamily);
    expect(style.fontWeight, AppTypography.display.fontWeight);
    expect(AppTypography.display.fontSize, 64);
  });

  testWidgets('the N-days numeral stays 64 px', (tester) async {
    await _home(tester, lastCheck: _fourDaysAgo);
    expect(find.text('Today'), findsNothing);
    // The month calendar also shows a "4"; the numeral is in the display face.
    final numeral = find.byWidgetPredicate(
      (w) =>
          w is Text &&
          w.data == '4' &&
          w.style?.fontFamily == AppTypography.display.fontFamily &&
          w.style?.fontWeight == AppTypography.display.fontWeight,
    );
    expect(numeral, findsOneWidget);
    expect(tester.widget<Text>(numeral).style!.fontSize, 64);
  });
}

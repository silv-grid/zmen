import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/effective_text_size.dart';
import 'helpers/fake_app_services.dart';

/// ELE-119: a History entry card fits its width at text scale 1.5 on 320 and
/// 393 wide screens, with and without stored metrics, and no word breaks.
HistoryEntry _entry(
  String id,
  DateTime at, {
  bool bare = false,
  bool noViscosity = false,
  String badge = 'low',
}) => HistoryEntry(
  id: id,
  title: 'Assessment',
  result: 'Normal',
  resultBadge: badge,
  sourceId: id,
  createdAt: at,
  phLevel: bare ? null : 7.4,
  spermConcentration: bare ? null : 42,
  viscosity: bare || noViscosity ? null : 55,
);

Future<void> _pump(
  WidgetTester tester,
  double width,
  double scale, {
  required bool bare,
}) async {
  tester.view.physicalSize = Size(width, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final entries = [
    _entry('a', DateTime(2026, 10, 1, 9, 14), bare: bare),
    _entry('b', DateTime(2026, 9, 29, 20, 2), bare: bare, badge: 'high'),
    _entry('c', DateTime(2026, 8, 4, 14, 15), noViscosity: true, badge: 'x'),
  ];
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: fakeServicesBuilder(context, child),
      ),
      home: HistoryPage(
        historyStream: () => Stream.value(entries),
        fillMetrics: (e) async => e,
        clock: () => DateTime(2026, 10, 1, 9, 30),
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
      for (final bare in [false, true]) {
        testWidgets('$width x$scale bare=$bare: no overflow, words whole, '
            'text at full size', (tester) async {
          await _pump(tester, width, scale, bare: bare);
          expect(tester.takeException(), isNull);
          for (final label in ['pH Level', 'Sperm count', 'Viscosity']) {
            final f = find.text(label).first;
            expect(wordsAreWhole(tester, f), isTrue, reason: label);
            final size = effectiveTextSize(
              tester,
              f,
              baseSize: 15,
              scale: scale,
            );
            expect(size, greaterThanOrEqualTo(15 * scale - 0.01));
          }
          for (final card in ['a', 'b', 'c']) {
            final rect = tester.getRect(find.byKey(Key('history-entry-$card')));
            expect(rect.right, lessThanOrEqualTo(width));
          }
          for (final p in tester.renderObjectList<RenderParagraph>(
            find.byType(RichText),
          )) {
            final right = p.localToGlobal(Offset(p.size.width, 0)).dx;
            expect(right, lessThanOrEqualTo(width + 0.01));
          }
        });
      }
    }
  }
}

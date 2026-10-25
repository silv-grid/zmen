import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/metric_row.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/effective_text_size.dart';
import 'helpers/fake_app_services.dart';

/// ELE-119 QA: History MetricRow with the bundled fonts. At 393 x1.0 every
/// row keeps label and value on one line (unchanged layout); where they do
/// not fit (320 x1.5) the value drops below the label, no word breaks, no
/// overflow, no text under its natural size.
HistoryEntry _entry(String id, {required bool bare}) => HistoryEntry(
  id: id,
  title: 'Assessment',
  result: 'Normal',
  resultBadge: 'normal',
  sourceId: id,
  createdAt: DateTime(2026, 10, 1, 9, 14),
  phLevel: bare ? null : 7.4,
  spermConcentration: bare ? null : 42,
  viscosity: bare ? null : 55,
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
        historyStream: () => Stream.value([_entry('a', bare: bare)]),
        fillMetrics: (e) async => e,
        clock: () => DateTime(2026, 10, 1, 9, 30),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Rect _in(WidgetTester tester, Finder row, String text) =>
    tester.getRect(find.descendant(of: row, matching: find.text(text)).first);

void main() {
  setUpAll(loadBundledFonts);

  for (final bare in [false, true]) {
    testWidgets('393 x1.0 bare=$bare: label and value share one line', (
      tester,
    ) async {
      await _pump(tester, 393, 1.0, bare: bare);
      expect(tester.takeException(), isNull);
      final rows = find.byType(MetricRow);
      expect(rows, findsNWidgets(3));
      for (final row in tester.widgetList<MetricRow>(rows)) {
        final f = find.byWidget(row);
        final label = _in(tester, f, row.label);
        final value = _in(tester, f, row.value);
        expect(
          (label.center.dy - value.center.dy).abs(),
          lessThan(2),
          reason: row.label,
        );
        expect(value.left, greaterThan(label.left), reason: row.label);
      }
    });
  }

  for (final bare in [false, true]) {
    testWidgets('320 x1.5 bare=$bare: labels whole, value on the line or '
        'below, never over the label', (tester) async {
      await _pump(tester, 320, 1.5, bare: bare);
      expect(tester.takeException(), isNull);
      var below = 0;
      for (final row in tester.widgetList<MetricRow>(find.byType(MetricRow))) {
        final f = find.byWidget(row);
        final labelFinder = find.descendant(
          of: f,
          matching: find.text(row.label),
        );
        expect(wordsAreWhole(tester, labelFinder), isTrue, reason: row.label);
        expect(
          effectiveTextSize(tester, labelFinder, baseSize: 15, scale: 1.5),
          greaterThanOrEqualTo(22.5 - 0.01),
          reason: row.label,
        );
        final label = _in(tester, f, row.label);
        final value = _in(tester, f, row.value);
        final beside = (label.center.dy - value.center.dy).abs() < 2;
        if (!beside) {
          below++;
          expect(
            value.top,
            greaterThanOrEqualTo(label.bottom - 0.5),
            reason: row.label,
          );
          expect(value.left, closeTo(label.left, 0.5), reason: row.label);
        } else {
          expect(value.left, greaterThanOrEqualTo(label.right - 0.5));
        }
      }
      // ignore: avoid_print
      print('ELE119 320 x1.5 bare=$bare rows with value below: $below');
      // "Not recorded" cannot sit beside "Viscosity" at this width.
      if (bare) expect(below, greaterThanOrEqualTo(1));
    });
  }

  testWidgets('Sperm count value and unit stay together, inside the card', (
    tester,
  ) async {
    await _pump(tester, 320, 1.5, bare: false);
    final row = find.widgetWithText(MetricRow, 'Sperm count');
    final rowRect = tester.getRect(row);
    final value = _in(tester, row, '42');
    final unit = _in(tester, row, 'M/mL');
    expect(unit.left, greaterThan(value.right - 0.5));
    expect((unit.center.dy - value.center.dy).abs(), lessThan(6));
    expect(unit.right, lessThanOrEqualTo(rowRect.right + 0.01));
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/trend_card.dart';

TrendChartLayout _layout(
  List<double> values, {
  double? low,
  bool minimum = true,
  Size size = const Size(329, 130),
  double scale = 1,
}) => TrendChartPainter(
  points: [for (final v in values) TrendPoint(value: v)],
  referenceLow: low,
  referenceIsMinimum: minimum && low != null,
  lineColor: Colors.blue,
  outlierColor: Colors.red,
  labelStyle: AppTypography.caption.copyWith(fontSize: 11),
  textScaler: TextScaler.linear(scale),
  outliers: const [],
).layout(size);

/// Every point inside the chart box, finite, and clear of the box edges.
void _expectWellFormed(TrendChartLayout l, Size size) {
  for (final p in l.points) {
    expect(p.dx, inInclusiveRange(0, size.width));
    expect(p.dy, inInclusiveRange(0, size.height));
    expect(p.dx.isFinite && p.dy.isFinite, isTrue);
  }
}

HistoryEntry _e(int i, {double? ph, double? conc}) => HistoryEntry(
  id: 'e$i',
  title: 'Assessment',
  result: 'Normal',
  resultBadge: 'low',
  sourceId: 'e$i',
  createdAt: DateTime(2026, 9, 1 + i),
  phLevel: ph,
  spermConcentration: conc,
);

Widget _cards(List<double> ph, List<double> conc, double width, double scale) {
  return MaterialApp(
    theme: AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 852),
        textScaler: TextScaler.linear(scale),
      ),
      child: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Builder(
            builder: (context) => Column(
              children: [
                TrendCard.ph(context, [
                  for (var i = 0; i < ph.length; i++) _e(i, ph: ph[i]),
                ]),
                const SizedBox(height: 12),
                TrendCard.concentration(context, [
                  for (var i = 0; i < conc.length; i++) _e(i, conc: conc[i]),
                ]),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('ELE-113 layout edge cases', () {
    const size = Size(329, 130);

    test('pH series with the WHO reference', () {
      _expectWellFormed(
        _layout([7.4, 7.0, 8.1, 7.6, 7.3, 7.9], low: 7.2),
        size,
      );
    });

    test('pH near the reference', () {
      for (final v in [
        [7.2],
        [7.21, 7.19],
        [7.2, 7.2, 7.2],
        [7.19, 7.2, 7.21, 7.2],
      ]) {
        _expectWellFormed(_layout(v, low: 7.2), size);
      }
    });

    test('reference far from the data', () {
      _expectWellFormed(_layout([8.8, 9.0, 9.2], low: 7.2), size);
    });

    test('concentration 0 to 300 and 15-34', () {
      _expectWellFormed(_layout([0, 120, 300, 210], low: 16), size);
      _expectWellFormed(_layout([22, 15, 34], low: 16), size);
    });

    test('flat series, with and without a reference', () {
      for (final low in [null, 7.2]) {
        _expectWellFormed(_layout([7.4, 7.4, 7.4], low: low), size);
      }
      _expectWellFormed(_layout([0, 0], low: null), size);
    });

    test('single point, zero value, tiny and huge ranges', () {
      final cases = <List<double>>[
        [7.4],
        [0],
        [0.001, 0.003],
        [0.0004, 0.0006],
        [1000000, 3000000],
        [-5, 5],
      ];
      for (final v in cases) {
        _expectWellFormed(_layout(v), size);
      }
    });

    test('no points and no reference draws nothing, no crash', () {
      final l = _layout(const []);
      expect(l.labels, isEmpty);
      expect(l.points, isEmpty);
    });

    test('the band starts at the left edge', () {
      final l = _layout([7.4, 7.0], low: 7.2);
      expect(l.band!.left, 0);
      expect(l.band!.right, size.width);
    });
  });

  group('ELE-113 Home trend cards', () {
    for (final width in [393.0, 320.0]) {
      for (final scale in [1.0, 1.5]) {
        for (final n in [1, 2, 12]) {
          testWidgets('$n points at ${width.toInt()}w, text x$scale', (
            tester,
          ) async {
            tester.view.physicalSize = Size(width, width == 393 ? 852 : 700);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.reset);
            final ph = [for (var i = 0; i < n; i++) 7.0 + (i * 37 % 13) / 10];
            final conc = [for (var i = 0; i < n; i++) 12.0 + (i * 53 % 29)];
            await tester.pumpWidget(_cards(ph, conc, width, scale));
            expect(tester.takeException(), isNull);

            final cards = find.byType(TrendCard);
            expect(cards, findsNWidgets(2));
            // Header latest value and status chip stay.
            expect(find.text(ph.last.toStringAsFixed(1)), findsWidgets);
            expect(
              find.text('${conc.last.toStringAsFixed(0)} M/mL'),
              findsOneWidget,
            );
            expect(find.byType(StatusPill), findsNWidgets(2));
          });
        }
      }
    }

    testWidgets('semantics keep the trend and the latest value', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_cards([7.4, 7.0, 7.9], [22, 15, 34], 393, 1));
      expect(
        find.bySemanticsLabel('pH level trend, latest 7.9'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Sperm concentration trend, latest 34'),
        findsOneWidget,
      );
      // Point labels are folded into the chart's label, not read one by one.
      expect(find.bySemanticsLabel('7.2'), findsNothing);
      handle.dispose();
    });
  });
}

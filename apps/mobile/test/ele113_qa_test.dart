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

List<double> _vals(TrendChartLayout l) => [for (final t in l.ticks) t.value];

int _decimals(String s) => s.contains('.') ? s.split('.')[1].length : 0;

/// A tick value is round when it is a whole multiple of 1, 2 or 5 x 10^k with
/// at most the chart's decimals.
void _expectWellFormed(TrendChartLayout l, Size size) {
  expect(l.ticks.length, inInclusiveRange(1, 4));
  final ys = [for (final t in l.ticks) t.y];
  expect(ys, [...ys]..sort(), reason: 'ticks are top to bottom');
  for (var i = 1; i < ys.length; i++) {
    expect(ys[i] - ys[i - 1], greaterThanOrEqualTo(10), reason: 'no overlap');
  }
  for (final t in l.ticks) {
    expect(t.y, inInclusiveRange(0, size.height));
    expect(t.value.isFinite, isTrue);
    expect(double.parse(t.label), closeTo(t.value, 0.006));
  }
  final d = _decimals(l.ticks.first.label);
  for (final t in l.ticks) {
    expect(_decimals(t.label), d, reason: 'same decimals per chart');
  }
  expect(l.axisWidth, greaterThan(0));
  for (final p in l.points) {
    expect(p.dx, greaterThan(l.axisWidth), reason: 'line clear of the axis');
    expect(p.dx, lessThanOrEqualTo(size.width));
    expect(p.dy.isFinite, isTrue);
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

Iterable<String> _chartTexts(WidgetTester tester, Finder card) => [
  for (final t in tester.widgetList<Text>(
    find.descendant(
      of: find.descendant(of: card, matching: find.byType(TrendChart)),
      matching: find.byType(Text),
    ),
  ))
    t.data!,
];

void main() {
  group('ELE-113 axis layout edge cases', () {
    const size = Size(329, 130);

    test('pH series with the WHO reference: reference first and kept', () {
      final l = _layout([7.4, 7.0, 8.1, 7.6, 7.3, 7.9], low: 7.2);
      _expectWellFormed(l, size);
      expect(_vals(l), contains(7.2));
      expect(l.ticks.map((t) => t.label), contains('7.2'));
    });

    test(
      'pH near the reference keeps the reference tick and spreads others',
      () {
        for (final v in [
          [7.2],
          [7.21, 7.19],
          [7.2, 7.2, 7.2],
          [7.19, 7.2, 7.21, 7.2],
        ]) {
          final l = _layout(v, low: 7.2);
          _expectWellFormed(l, size);
          expect(
            _vals(l).any((x) => (x - 7.2).abs() < 1e-9),
            isTrue,
            reason: '$v',
          );
        }
      },
    );

    test('reference far from the data is still labelled', () {
      final l = _layout([8.8, 9.0, 9.2], low: 7.2);
      _expectWellFormed(l, size);
      expect(_vals(l), contains(7.2));
    });

    test('concentration 0 to 300 gets round ticks', () {
      final l = _layout([0, 120, 300, 210], low: 16);
      _expectWellFormed(l, size);
      expect(_vals(l), contains(16));
      expect(_vals(l), contains(300));
      final others = _vals(l).where((v) => v != 16);
      for (final v in others) {
        expect(v % 50, 0, reason: 'round value, got $v');
      }
    });

    test('concentration 15-34 with reference 16', () {
      final l = _layout([22, 15, 34], low: 16);
      _expectWellFormed(l, size);
      expect(l.ticks.map((t) => t.label), contains('16'));
      for (final t in l.ticks) {
        expect(t.label.contains('.'), isFalse);
      }
    });

    test('flat series, with and without a reference', () {
      for (final low in [null, 7.2]) {
        final l = _layout([7.4, 7.4, 7.4], low: low);
        _expectWellFormed(l, size);
        expect(l.ticks.map((t) => t.label).toSet().length, l.ticks.length);
      }
      final zero = _layout([0, 0], low: null);
      _expectWellFormed(zero, size);
      expect(zero.ticks.map((t) => t.label).toSet().length, zero.ticks.length);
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
        final l = _layout(v);
        _expectWellFormed(l, size);
      }
    });

    test('no points and no reference draws nothing, no crash', () {
      final l = _layout(const []);
      expect(l.ticks, isEmpty);
      expect(l.points, isEmpty);
    });

    test('labels never overlap at 1.5x text on a short chart', () {
      final l = _layout(
        [7.4, 7.0, 8.1],
        low: 7.2,
        size: const Size(288, 100),
        scale: 1.5,
      );
      final ys = [for (final t in l.ticks) t.y];
      for (var i = 1; i < ys.length; i++) {
        expect(ys[i] - ys[i - 1], greaterThanOrEqualTo(11 * 1.5));
      }
    });

    test('the band starts at the left edge so it runs behind the axis', () {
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
            final phTexts = _chartTexts(tester, cards.at(0));
            final cTexts = _chartTexts(tester, cards.at(1));
            expect(phTexts, contains('7.2'));
            expect(cTexts, contains('16'));
            expect(phTexts.length, inInclusiveRange(2, 4));
            expect(cTexts.length, inInclusiveRange(2, 4));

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

    testWidgets('no per-point labels with many points', (tester) async {
      final ph = [7.43, 7.61, 7.07, 7.88, 7.35, 7.52, 7.91, 7.14, 7.77, 7.29];
      await tester.pumpWidget(_cards(ph, [20, 30], 393, 1));
      final texts = _chartTexts(tester, find.byType(TrendCard).first).toList();
      expect(texts.length, lessThanOrEqualTo(4));
      for (final v in ph) {
        expect(texts, isNot(contains(v.toStringAsFixed(2))));
      }
    });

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
      // Tick labels are folded into the chart's label, not read one by one.
      expect(find.bySemanticsLabel('7.2'), findsNothing);
      handle.dispose();
    });
  });
}

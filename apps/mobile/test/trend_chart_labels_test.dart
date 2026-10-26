import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/trend_chart.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/trend_card.dart';

import 'helpers/bundled_fonts.dart';

/// ELE-125: a label on every point, no axis, and no label ever over the line,
/// a marker, the WHO line or another label.

Widget _host(Widget child, {required double width, required double scale}) =>
    MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 852),
          textScaler: TextScaler.linear(scale),
        ),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(width: width - 32 - 32, child: child),
            ),
          ),
        ),
      ),
    );

TrendChart _chart(
  List<double> values, {
  double? low = 7.2,
  bool dates = false,
  double height = 130,
}) => TrendChart(
  height: height,
  referenceLow: low,
  referenceIsMinimum: low != null,
  semanticLabel: null,
  points: [
    for (var i = 0; i < values.length; i++)
      TrendPoint(
        value: values[i],
        label: dates && (i == 0 || i == values.length ~/ 2)
            ? 'Sep ${i + 1}'
            : values[i].toStringAsFixed(1),
      ),
  ],
);

List<double> _series(int n, {double base = 7.0, double span = 1.3}) => [
  for (var i = 0; i < n; i++) base + (i * 37 % 13) / 13 * span,
];

TrendChartPainter _painter(WidgetTester tester) =>
    tester
            .widgetList<CustomPaint>(
              find.descendant(
                of: find.byType(TrendChart),
                matching: find.byType(CustomPaint),
              ),
            )
            .first
            .painter!
        as TrendChartPainter;

/// Points along the drawn polyline, every ~1 px.
Iterable<Offset> _lineSamples(List<Offset> pts) sync* {
  for (var i = 0; i + 1 < pts.length; i++) {
    final a = pts[i];
    final b = pts[i + 1];
    final n = math.max(1, (b - a).distance.ceil());
    for (var k = 0; k <= n; k++) {
      yield Offset.lerp(a, b, k / n)!;
    }
  }
}

/// Label rects as rendered, relative to the chart box.
List<Rect> _labelRects(WidgetTester tester) {
  final box = tester.getTopLeft(find.byType(TrendChart));
  return [
    for (final e
        in find
            .descendant(
              of: find.byType(TrendChart),
              matching: find.byType(Text),
            )
            .evaluate())
      tester.getRect(find.byWidget(e.widget)).shift(-box),
  ];
}

void _expectClear(WidgetTester tester, {String reason = ''}) {
  final size = tester.getSize(find.byType(TrendChart));
  final layout = _painter(tester).layout(size);
  final rects = _labelRects(tester);
  final bounds = Offset.zero & size;
  for (var i = 0; i < rects.length; i++) {
    final r = rects[i];
    expect(
      r.left >= 0 &&
          r.top >= 0 &&
          r.right <= bounds.right + 0.01 &&
          r.bottom <= bounds.bottom,
      isTrue,
      reason: '$reason label $i $r outside $bounds',
    );
    for (var j = i + 1; j < rects.length; j++) {
      expect(
        r.overlaps(rects[j]),
        isFalse,
        reason: '$reason labels $i and $j overlap',
      );
    }
    for (final p in layout.points) {
      expect(
        r.overlaps(Rect.fromCircle(center: p, radius: 5)),
        isFalse,
        reason: '$reason label $i covers a marker',
      );
    }
    for (final s in _lineSamples(layout.points)) {
      expect(r.contains(s), isFalse, reason: '$reason label $i on the line');
    }
    final band = layout.band;
    if (band != null) {
      expect(
        r.top < band.bottom && r.bottom > band.bottom,
        isFalse,
        reason: '$reason label $i crosses the WHO line',
      );
    }
  }
}

void main() {
  group('TrendChart per-point labels (ELE-125)', () {
    testWidgets('every point with a label gets real Text, and no axis', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(_chart([7.4, 7.0, 8.1, 7.6, 7.3]), width: 393, scale: 1),
      );
      for (final t in ['7.4', '7.0', '8.1', '7.6', '7.3']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      // The reference value is not an axis label any more.
      expect(find.text('7.2'), findsNothing);
      expect(_painter(tester).layout(const Size(300, 130)).labels.length, 5);
    });

    testWidgets('a point without a label gets none; dates sit on first and '
        'middle', (tester) async {
      await tester.pumpWidget(
        _host(
          TrendChart(
            points: [
              const TrendPoint(value: 7.4, label: 'Sep 1'),
              const TrendPoint(value: 7.6),
              const TrendPoint(value: 7.5, label: 'Sep 3'),
              const TrendPoint(value: 7.7),
              const TrendPoint(value: 7.9, label: '7.9'),
            ],
          ),
          width: 393,
          scale: 1,
        ),
      );
      expect(find.text('Sep 1'), findsOneWidget);
      expect(find.text('Sep 3'), findsOneWidget);
      expect(find.text('7.9'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(TrendChart),
          matching: find.byType(Text),
        ),
        findsNWidgets(3),
      );
    });

    testWidgets('labels keep their 393 x1.0 font size at every scale', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(_chart([7.4, 7.0, 8.1]), width: 320, scale: 1.5),
      );
      final text = tester.widget<Text>(find.text('7.4'));
      expect(text.style!.fontSize, 11);
      expect(text.textScaler, isNull, reason: 'scaled by MediaQuery');
      expect(text.maxLines, 1);
    });

    for (final width in [393.0, 320.0]) {
      for (final scale in [1.0, 1.5]) {
        for (final n in [1, 2, 5, 12]) {
          testWidgets('$n points at ${width.toInt()}w x$scale: labels clear', (
            tester,
          ) async {
            await tester.pumpWidget(
              _host(
                _chart(_series(n), dates: n > 2),
                width: width,
                scale: scale,
              ),
            );
            expect(tester.takeException(), isNull);
            _expectClear(tester, reason: '$n/$width/$scale');
            // First and last are always kept.
            final n0 = _labelRects(tester).length;
            expect(n0, greaterThanOrEqualTo(math.min(n, 2)));
            expect(
              find.text(_series(n).last.toStringAsFixed(1)),
              findsWidgets,
              reason: 'last point keeps its label',
            );
          });
        }
      }
    }

    for (final scale in [1.0, 1.5]) {
      testWidgets('flat series x$scale', (tester) async {
        await tester.pumpWidget(
          _host(_chart([7.4, 7.4, 7.4, 7.4, 7.4]), width: 393, scale: scale),
        );
        expect(tester.takeException(), isNull);
        _expectClear(tester, reason: 'flat');
      });

      testWidgets('values hugging the WHO line x$scale', (tester) async {
        await tester.pumpWidget(
          _host(
            _chart([7.21, 7.19, 7.2, 7.22, 7.18, 7.2, 7.25, 7.15]),
            width: 393,
            scale: scale,
          ),
        );
        expect(tester.takeException(), isNull);
        _expectClear(tester, reason: 'near WHO');
      });

      testWidgets('zig-zag steep line x$scale', (tester) async {
        await tester.pumpWidget(
          _host(
            _chart([6.0, 9.0, 6.1, 9.1, 6.2, 9.0, 6.0, 8.9]),
            width: 320,
            scale: scale,
          ),
        );
        _expectClear(tester, reason: 'zig-zag');
      });
    }

    testWidgets('first, last and out-of-range labels win when others drop', (
      tester,
    ) async {
      final values = [7.0, 7.4, 7.5, 7.3, 7.6, 6.9, 7.4, 7.5];
      await tester.pumpWidget(_host(_chart(values), width: 320, scale: 1.5));
      _expectClear(tester, reason: 'dense');
      final layout = _painter(
        tester,
      ).layout(tester.getSize(find.byType(TrendChart)));
      final kept = {for (final l in layout.labels) l.index};
      expect(kept, containsAll([0, values.length - 1, 5]));
    });

    testWidgets('a pathological all-outlier series stays clear and keeps '
        'the first point', (tester) async {
      final values = [7.0, 7.1, 6.9, 7.0, 7.1, 6.8, 7.0, 7.1, 6.9, 7.0, 7.1];
      await tester.pumpWidget(_host(_chart(values), width: 320, scale: 1.5));
      _expectClear(tester, reason: 'dense outliers');
      final layout = _painter(
        tester,
      ).layout(tester.getSize(find.byType(TrendChart)));
      expect({for (final l in layout.labels) l.index}, contains(0));
    });

    testWidgets('semantics label still sits on the chart', (tester) async {
      await tester.pumpWidget(
        _host(
          TrendChart(
            semanticLabel: 'pH trend',
            points: const [
              TrendPoint(value: 7.4, label: '7.4'),
              TrendPoint(value: 7.0, label: '7.0'),
            ],
          ),
          width: 393,
          scale: 1,
        ),
      );
      expect(find.bySemanticsLabel('pH trend'), findsOneWidget);
    });
  });

  // F-14: with the phone's fonts, random Home data lost its first or last
  // label in about 2% of charts.
  group('Home cards keep first and last labels (F-14)', () {
    setUpAll(loadBundledFonts);

    HistoryEntry entry(int i, {double? ph, double? conc}) => HistoryEntry(
      id: 'e$i',
      title: 'Assessment',
      result: 'Normal',
      resultBadge: 'normal',
      sourceId: 'e$i',
      createdAt: DateTime(2026, 9, 1 + i, 8),
      phLevel: ph,
      spermConcentration: conc,
    );

    for (final width in [393.0, 320.0]) {
      for (final scale in [1.0, 1.5]) {
        testWidgets('seeded random series at ${width.toInt()} x$scale', (
          tester,
        ) async {
          tester.view.physicalSize = Size(width, 1000);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          final rng = math.Random(125 + width.toInt() + (scale * 10).toInt());
          for (var run = 0; run < 120; run++) {
            // Half Home-sized (2-5 whole values), half 1-12 with one decimal.
            final whole = run.isEven;
            final n = whole ? 2 + rng.nextInt(4) : 1 + rng.nextInt(12);
            double pick(double lo, double hi) {
              final v = lo + rng.nextDouble() * (hi - lo);
              return whole ? v.roundToDouble() : (v * 10).round() / 10;
            }

            final ph = [for (var i = 0; i < n; i++) pick(6.5, 8.5)];
            final conc = [for (var i = 0; i < n; i++) pick(5, 80)];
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
                  body: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.pageGutter,
                    ),
                    child: Builder(
                      builder: (context) => Column(
                        children: [
                          TrendCard.ph(context, [
                            for (var i = 0; i < n; i++) entry(i, ph: ph[i]),
                          ]),
                          TrendCard.concentration(context, [
                            for (var i = 0; i < n; i++)
                              entry(i, conc: conc[i]),
                          ]),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
            final charts = find.byType(TrendChart);
            // ELE-140 (D15): one result shows the first-result note instead.
            if (n == 1) {
              expect(charts, findsNothing);
              expect(
                find.text('Your trend appears after your next test.'),
                findsNWidgets(2),
              );
              continue;
            }
            for (var c = 0; c < 2; c++) {
              final why = '${c == 0 ? 'pH $ph' : 'conc $conc'} '
                  '${width.toInt()} x$scale';
              final chart = charts.at(c);
              final painter =
                  tester
                          .widget<CustomPaint>(
                            find.descendant(
                              of: chart,
                              matching: find.byType(CustomPaint),
                            ),
                          )
                          .painter!
                      as TrendChartPainter;
              final size = tester.getSize(chart);
              final layout = painter.layout(size);
              final kept = {for (final l in layout.labels) l.index};
              expect(kept, containsAll({0, n - 1}), reason: why);
              _expectLayoutClear(layout, size, why);
            }
          }
        });
      }
    }
  });
}

/// [_expectClear] on the painter's layout alone, for charts that share a tree.
void _expectLayoutClear(TrendChartLayout layout, Size size, String why) {
  final bounds = Offset.zero & size;
  final rects = [for (final l in layout.labels) l.rect];
  for (var i = 0; i < rects.length; i++) {
    final r = rects[i];
    expect(
      r.left >= 0 &&
          r.top >= 0 &&
          r.right <= bounds.right + 0.01 &&
          r.bottom <= bounds.bottom + 0.01,
      isTrue,
      reason: '$why label $i $r outside $bounds',
    );
    for (var j = i + 1; j < rects.length; j++) {
      expect(r.overlaps(rects[j]), isFalse, reason: '$why labels $i, $j');
    }
    for (final p in layout.points) {
      expect(
        r.overlaps(Rect.fromCircle(center: p, radius: 6)),
        isFalse,
        reason: '$why label $i covers a marker',
      );
    }
    for (final s in _lineSamples(layout.points)) {
      expect(r.contains(s), isFalse, reason: '$why label $i on the line');
    }
    final band = layout.band;
    if (band != null) {
      expect(
        r.top < band.bottom && r.bottom > band.bottom,
        isFalse,
        reason: '$why label $i crosses the WHO line',
      );
    }
  }
}

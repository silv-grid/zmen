import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/trend_chart.dart';

Widget _host(Widget child, {double width = 393, double scale = 1}) =>
    MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 852),
          textScaler: TextScaler.linear(scale),
        ),
        child: Scaffold(
          body: Center(
            child: SizedBox(width: width - 32, child: child),
          ),
        ),
      ),
    );

Finder get _ticks =>
    find.descendant(of: find.byType(TrendChart), matching: find.byType(Text));

List<String> _tickTexts(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(_ticks)) t.data!,
];

TrendChart _ph(List<double> values) => TrendChart(
  points: [for (final v in values) TrendPoint(value: v)],
  referenceLow: 7.2,
  referenceIsMinimum: true,
  semanticLabel: 'pH trend',
);

void main() {
  group('TrendChart left value axis', () {
    testWidgets('draws a few tick labels and none per point', (tester) async {
      await tester.pumpWidget(_host(_ph([7.4, 7.0, 8.1, 7.6, 7.3, 7.9])));
      final texts = _tickTexts(tester);
      expect(texts.length, inInclusiveRange(2, 4));
      // Six points, but no label for any individual reading.
      expect(texts.contains('7.6'), isFalse);
      expect(texts.contains('7.9'), isFalse);
    });

    testWidgets('pH axis shows the WHO reference value', (tester) async {
      await tester.pumpWidget(_host(_ph([7.4, 7.0, 8.1])));
      expect(_tickTexts(tester), contains('7.2'));
    });

    testWidgets('concentration axis shows the WHO reference value', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const TrendChart(
            points: [
              TrendPoint(value: 22),
              TrendPoint(value: 15),
              TrendPoint(value: 34),
            ],
            referenceLow: 16,
            referenceIsMinimum: true,
          ),
        ),
      );
      expect(_tickTexts(tester), contains('16'));
    });

    testWidgets('ticks are round and stable for small data changes', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const TrendChart(
            points: [TrendPoint(value: 21), TrendPoint(value: 34)],
          ),
        ),
      );
      final before = _tickTexts(tester);
      await tester.pumpWidget(
        _host(
          const TrendChart(
            points: [TrendPoint(value: 21.3), TrendPoint(value: 34.2)],
          ),
        ),
      );
      expect(_tickTexts(tester), before);
      for (final t in before) {
        expect(double.parse(t) % 5, 0);
      }
    });

    testWidgets('a flat series gets distinct ticks around its value', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const TrendChart(
            points: [TrendPoint(value: 7.4), TrendPoint(value: 7.4)],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final texts = _tickTexts(tester);
      expect(texts.length, greaterThanOrEqualTo(2));
      expect(texts.toSet().length, texts.length);
      final values = texts.map(double.parse).toList()..sort();
      expect(values.first, lessThan(7.4));
      expect(values.last, greaterThan(7.4));
    });

    testWidgets('a single point has an axis and sits inside the plot', (
      tester,
    ) async {
      await tester.pumpWidget(_host(_ph([7.4])));
      expect(tester.takeException(), isNull);
      expect(_tickTexts(tester), contains('7.2'));
      final painter =
          tester
                  .widget<CustomPaint>(
                    find.descendant(
                      of: find.byType(TrendChart),
                      matching: find.byType(CustomPaint),
                    ),
                  )
                  .painter!
              as TrendChartPainter;
      final p = painter.layout(const Size(300, 140)).points.single;
      expect(p.dx, inInclusiveRange(0, 300));
      expect(p.dy, inInclusiveRange(0, 140));
    });

    testWidgets('no overflow at 320 wide and 1.5x text', (tester) async {
      await tester.pumpWidget(
        _host(
          _ph([7.4, 7.0, 8.1, 7.6, 7.3, 7.9, 7.1, 7.5, 7.7, 7.2]),
          width: 320,
          scale: 1.5,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(_tickTexts(tester), contains('7.2'));
    });

    testWidgets('the semantics label stays on the chart', (tester) async {
      await tester.pumpWidget(_host(_ph([7.4, 7.0])));
      expect(find.bySemanticsLabel('pH trend'), findsOneWidget);
    });
  });
}

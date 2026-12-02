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

TrendChart _ph(List<double> values) => TrendChart(
  points: [for (final v in values) TrendPoint(value: v)],
  referenceLow: 7.2,
  referenceIsMinimum: true,
  semanticLabel: 'pH trend',
);

void main() {
  group('TrendChart without an axis', () {
    testWidgets('a flat series renders without errors', (tester) async {
      await tester.pumpWidget(
        _host(
          const TrendChart(
            points: [TrendPoint(value: 7.4), TrendPoint(value: 7.4)],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a single point sits inside the plot', (tester) async {
      await tester.pumpWidget(_host(_ph([7.4])));
      expect(tester.takeException(), isNull);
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
    });

    testWidgets('no value axis: the reference value is not drawn as text', (
      tester,
    ) async {
      await tester.pumpWidget(_host(_ph([7.4, 7.0, 8.1])));
      expect(
        find.descendant(
          of: find.byType(TrendChart),
          matching: find.byType(Text),
        ),
        findsNothing,
        reason: 'points without a label draw no text',
      );
    });

    testWidgets('the semantics label stays on the chart', (tester) async {
      await tester.pumpWidget(_host(_ph([7.4, 7.0])));
      expect(find.bySemanticsLabel('pH trend'), findsOneWidget);
    });
  });
}

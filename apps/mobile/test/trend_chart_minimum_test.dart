import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/trend_chart.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: Center(child: child)),
);

TrendChartPainter _painter(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(TrendChart),
      matching: find.byType(CustomPaint),
    ),
  );
  return paint.painter! as TrendChartPainter;
}

const _points = [
  TrendPoint(value: 22),
  TrendPoint(value: 15),
  TrendPoint(value: 34),
];

void main() {
  group('TrendChart with a minimum-only reference', () {
    testWidgets('shades from the threshold up to the top of the plot', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const TrendChart(
            points: _points,
            referenceLow: 16,
            referenceIsMinimum: true,
          ),
        ),
      );
      final layout = _painter(tester).layout(const Size(300, 140));
      final band = layout.band!;
      // 34 is the highest value: it sits at the top edge of the plot, so the
      // band reaches at least that high, and the threshold is its bottom edge.
      expect(band.top, lessThanOrEqualTo(layout.points[2].dy));
      expect(band.bottom, greaterThan(layout.points[2].dy));
      // 15 is below the threshold, 22 above it.
      expect(layout.points[1].dy, greaterThan(band.bottom));
      expect(layout.points[0].dy, lessThan(band.bottom));
    });

    testWidgets('only values below the minimum are outliers', (tester) async {
      await tester.pumpWidget(
        _host(
          const TrendChart(
            points: _points,
            referenceLow: 16,
            referenceIsMinimum: true,
          ),
        ),
      );
      expect(_painter(tester).outliers, [1]);
    });

    testWidgets('a value equal to the minimum is not an outlier', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const TrendChart(
            points: [TrendPoint(value: 16), TrendPoint(value: 17)],
            referenceLow: 16,
            referenceIsMinimum: true,
          ),
        ),
      );
      expect(_painter(tester).outliers, isEmpty);
    });
  });

  group('TrendChart default behaviour is unchanged', () {
    testWidgets('a lone referenceLow still draws no band and no outliers', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const TrendChart(points: _points, referenceLow: 16)),
      );
      final p = _painter(tester);
      expect(p.layout(const Size(300, 140)).band, isNull);
      expect(p.outliers, isEmpty);
    });

    testWidgets('a two-sided band is unchanged', (tester) async {
      await tester.pumpWidget(
        _host(
          const TrendChart(
            points: [TrendPoint(value: 7.3), TrendPoint(value: 8.1)],
            referenceLow: 7.2,
            referenceHigh: 8.0,
          ),
        ),
      );
      final p = _painter(tester);
      expect(p.outliers, [1]);
      final band = p.layout(const Size(300, 140)).band!;
      expect(band.left, 0);
      expect(band.right, 300);
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: child,
    ),
  ),
);

T _painter<T extends CustomPainter>(WidgetTester tester) {
  final paint = tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .firstWhere((p) => p.painter is T);
  return paint.painter! as T;
}

void main() {
  group('RangeBar', () {
    testWidgets('reference window and marker as fractions of the scale', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const RangeBar(
            value: 7.4,
            min: 6.8,
            max: 8.4,
            referenceStart: 7.2,
            referenceEnd: 8.0,
            markerLabel: '7.4',
            startCaption: '6.8 Acidic',
            endCaption: '8.4 Alkaline',
            semanticLabel: 'pH 7.4, reference 7.2 to 8.0',
          ),
        ),
      );
      final p = _painter<RangeBarPainter>(tester);
      expect(p.markerFraction, closeTo((7.4 - 6.8) / 1.6, 1e-9));
      expect(p.windowStart, closeTo((7.2 - 6.8) / 1.6, 1e-9));
      expect(p.windowEnd, closeTo((8.0 - 6.8) / 1.6, 1e-9));
      expect(find.text('7.4'), findsOneWidget);
      expect(find.text('6.8 Acidic'), findsOneWidget);
      expect(find.text('8.4 Alkaline'), findsOneWidget);
      expect(
        find.bySemanticsLabel('pH 7.4, reference 7.2 to 8.0'),
        findsOneWidget,
      );
    });

    testWidgets('a value outside the scale clamps the marker to the edge', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const RangeBar(value: 9.9, min: 6.8, max: 8.4)),
      );
      expect(_painter<RangeBarPainter>(tester).markerFraction, 1);

      await tester.pumpWidget(
        _host(const RangeBar(value: 1, min: 6.8, max: 8.4)),
      );
      expect(_painter<RangeBarPainter>(tester).markerFraction, 0);
    });

    testWidgets('a single threshold has no reference window (D1)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const RangeBar(value: 7.4, min: 6.8, max: 8.4, threshold: 7.2)),
      );
      final p = _painter<RangeBarPainter>(tester);
      expect(p.windowStart, isNull);
      expect(p.windowEnd, isNull);
      expect(p.thresholdFraction, closeTo(0.25, 1e-9));
    });

    testWidgets('a lower bound alone runs the window to the scale end', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const RangeBar(
            value: 7.4,
            min: 6.8,
            max: 8.4,
            referenceStart: 7.2,
            caretMarker: true,
            markerLabel: '7.4',
          ),
        ),
      );
      final p = _painter<RangeBarPainter>(tester);
      expect(p.windowStart, closeTo(0.25, 1e-9));
      expect(p.windowEnd, 1);
      // The caret replaces the circle on the track.
      expect(p.markerFraction, isNull);
      expect(find.byIcon(Icons.arrow_drop_up), findsOneWidget);
      expect(find.text('7.4'), findsOneWidget);
    });

    testWidgets('progress variant fills from zero to the value', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const RangeBar.progress(value: 42, max: 100, threshold: 16)),
      );
      final p = _painter<RangeBarPainter>(tester);
      expect(p.fillFraction, closeTo(0.42, 1e-9));
      expect(p.thresholdFraction, closeTo(0.16, 1e-9));
      expect(p.markerFraction, isNull);
    });

    testWidgets('repaints when the value changes', (tester) async {
      await tester.pumpWidget(
        _host(const RangeBar(value: 7.4, min: 6.8, max: 8.4)),
      );
      final before = _painter<RangeBarPainter>(tester);
      await tester.pumpWidget(
        _host(const RangeBar(value: 7.9, min: 6.8, max: 8.4)),
      );
      final after = _painter<RangeBarPainter>(tester);
      expect(after.shouldRepaint(before), isTrue);
    });
  });

  group('TrendChart', () {
    const points = [
      TrendPoint(value: 7.2, label: 'Aug 4'),
      TrendPoint(value: 7.3, label: 'Sep 20'),
      TrendPoint(value: 8.1, label: '8.1'),
      TrendPoint(value: 7.4, label: '7.4'),
    ];

    testWidgets('lays points left to right, higher values higher up', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const TrendChart(
            points: points,
            referenceLow: 7.2,
            referenceHigh: 8.0,
            semanticLabel: 'pH trend',
          ),
        ),
      );
      final p = _painter<TrendChartPainter>(tester);
      final o = p.layout(const Size(300, 140)).points;
      expect(o.length, 4);
      for (var i = 1; i < o.length; i++) {
        expect(o[i].dx, greaterThan(o[i - 1].dx));
      }
      // 8.1 is the highest value, so the smallest y.
      expect(o[2].dy, lessThan(o[0].dy));
      expect(o[2].dy, lessThan(o[3].dy));
      expect(find.bySemanticsLabel('pH trend'), findsOneWidget);
    });

    testWidgets('the reference band covers 7.2 to 8.0 inside the plot', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const TrendChart(
            points: points,
            referenceLow: 7.2,
            referenceHigh: 8.0,
          ),
        ),
      );
      final layout = _painter<TrendChartPainter>(
        tester,
      ).layout(const Size(300, 140));
      final band = layout.band!;
      expect(band.top, lessThan(band.bottom));
      expect(band.top, greaterThanOrEqualTo(0));
      expect(band.bottom, lessThanOrEqualTo(140));
      // 8.1 is above the band's top edge, 7.4 inside.
      expect(layout.points[2].dy, lessThan(band.top));
      expect(layout.points[3].dy, inInclusiveRange(band.top, band.bottom));
    });

    testWidgets('points outside the band are outliers by default', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const TrendChart(
            points: points,
            referenceLow: 7.2,
            referenceHigh: 8.0,
          ),
        ),
      );
      expect(_painter<TrendChartPainter>(tester).outliers, [2]);
    });

    testWidgets('a custom outlier test wins', (tester) async {
      await tester.pumpWidget(
        _host(TrendChart(points: points, isOutlier: (p) => p.value < 7.25)),
      );
      expect(_painter<TrendChartPainter>(tester).outliers, [0]);
    });

    testWidgets('empty and single-point series render without errors', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const TrendChart(points: [])));
      expect(tester.takeException(), isNull);
      expect(
        _painter<TrendChartPainter>(tester).layout(const Size(300, 140)).points,
        isEmpty,
      );

      await tester.pumpWidget(
        _host(const TrendChart(points: [TrendPoint(value: 7.4)])),
      );
      expect(tester.takeException(), isNull);
      final one = _painter<TrendChartPainter>(
        tester,
      ).layout(const Size(300, 140)).points;
      expect(one.length, 1);
      expect(one.single.dx, inInclusiveRange(0, 300));
      expect(one.single.dy, inInclusiveRange(0, 140));
    });

    testWidgets('equal values do not divide by zero', (tester) async {
      await tester.pumpWidget(
        _host(
          const TrendChart(
            points: [TrendPoint(value: 7.4), TrendPoint(value: 7.4)],
          ),
        ),
      );
      final o = _painter<TrendChartPainter>(
        tester,
      ).layout(const Size(300, 140)).points;
      expect(o.every((p) => p.dy.isFinite), isTrue);
    });
  });

  group('HospitalCard', () {
    HospitalCard card({
      String? phone = '+63 2 1234',
      VoidCallback? onCall,
      VoidCallback? onDirections,
    }) => HospitalCard(
      name: 'St. Jude Urology',
      distanceLabel: '1.2 km away',
      categoryLabel: 'Specialized Care',
      typeIcon: Icons.apartment,
      phone: phone,
      onCall: onCall,
      onDirections: onDirections,
    );

    testWidgets('shows name, distance, category and both actions', (
      tester,
    ) async {
      await tester.pumpWidget(_host(card(onCall: () {}, onDirections: () {})));
      expect(find.text('St. Jude Urology'), findsOneWidget);
      expect(find.text('1.2 km away'), findsOneWidget);
      expect(find.text('Specialized Care'), findsOneWidget);
      expect(find.byIcon(Icons.apartment), findsOneWidget);
      expect(find.widgetWithText(TonalButton, 'Call'), findsOneWidget);
      expect(find.widgetWithText(PrimaryButton, 'Directions'), findsOneWidget);
    });

    testWidgets('Call and Directions fire their callbacks', (tester) async {
      var calls = 0;
      var routes = 0;
      await tester.pumpWidget(
        _host(card(onCall: () => calls++, onDirections: () => routes++)),
      );
      await tester.tap(find.text('Call'));
      await tester.tap(find.text('Directions'));
      expect(calls, 1);
      expect(routes, 1);
    });

    testWidgets('Call is absent when there is no phone', (tester) async {
      var routes = 0;
      await tester.pumpWidget(
        _host(card(phone: null, onCall: () {}, onDirections: () => routes++)),
      );
      expect(find.byType(TonalButton), findsNothing);
      expect(find.text('Call'), findsNothing);
      await tester.tap(find.text('Directions'));
      expect(routes, 1);
    });

    testWidgets('Directions takes the full width without a phone', (
      tester,
    ) async {
      await tester.pumpWidget(_host(card(onCall: () {}, onDirections: () {})));
      final shared = tester.getSize(find.byType(PrimaryButton)).width;
      await tester.pumpWidget(
        _host(card(phone: null, onCall: () {}, onDirections: () {})),
      );
      final full = tester.getSize(find.byType(PrimaryButton)).width;
      expect(full, greaterThan(shared * 1.9));
    });

    testWidgets('tapping the card body reports onTap', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          HospitalCard(
            name: 'X',
            distanceLabel: '1 km away',
            categoryLabel: 'Y',
            typeIcon: Icons.apartment,
            onDirections: () {},
            onTap: () => taps++,
          ),
        ),
      );
      await tester.tap(find.text('X'));
      expect(taps, 1);
    });
  });

  group('MapMarker', () {
    BoxDecoration deco(WidgetTester tester, Key key) =>
        tester.widget<DecoratedBox>(find.byKey(key)).decoration
            as BoxDecoration;

    testWidgets('user marker is a primary dot', (tester) async {
      await tester.pumpWidget(_host(const MapMarker.user()));
      final d = deco(tester, const ValueKey('map-marker-user'));
      expect(d.shape, BoxShape.circle);
      expect(d.color, AppColors.primary);
    });

    testWidgets('facility marker: white rounded square with a type icon', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const MapMarker.facility(icon: Icons.local_hospital)),
      );
      final d = deco(tester, const ValueKey('map-marker-facility'));
      expect(d.color, AppColors.surfaceContainerLowest);
      expect(d.shape, BoxShape.rectangle);
      expect(d.borderRadius, isNotNull);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.local_hospital)).color,
        AppColors.primary,
      );
    });

    testWidgets('selected facility marker is primary with a white icon', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const MapMarker.facility(icon: Icons.local_hospital, selected: true),
        ),
      );
      final d = deco(tester, const ValueKey('map-marker-facility'));
      expect(d.color, AppColors.primary);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.local_hospital)).color,
        AppColors.onPrimary,
      );
    });
  });

  group('HospitalDetailsSheet', () {
    Widget sheet({VoidCallback? onCall}) => HospitalDetailsSheet(
      name: 'Metropolitan Medical Center',
      categoryLabel: 'Specialized Andrology',
      distanceLabel: '2.8 km',
      address: '123 Rizal Ave, Manila',
      typeIcon: Icons.local_hospital,
      onCall: onCall,
      onDirections: () {},
    );

    testWidgets('shows the facility details', (tester) async {
      await tester.pumpWidget(_host(sheet(onCall: () {})));
      expect(find.text('Metropolitan Medical Center'), findsOneWidget);
      expect(find.text('Specialized Andrology'), findsOneWidget);
      expect(find.text('123 Rizal Ave, Manila'), findsOneWidget);
      expect(find.text('2.8 km'), findsOneWidget);
      expect(find.widgetWithText(TonalButton, 'Call'), findsOneWidget);
      expect(find.widgetWithText(PrimaryButton, 'Directions'), findsOneWidget);
    });

    testWidgets('Call is absent without a phone callback', (tester) async {
      await tester.pumpWidget(_host(sheet()));
      expect(find.byType(TonalButton), findsNothing);
      expect(find.text('Call'), findsNothing);
      expect(find.widgetWithText(PrimaryButton, 'Directions'), findsOneWidget);
    });

    testWidgets('showHospitalDetailsSheet opens it as a bottom sheet', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showHospitalDetailsSheet(
                  context,
                  name: 'Clinic',
                  categoryLabel: 'Urology',
                  distanceLabel: '1 km',
                  typeIcon: Icons.local_hospital,
                  onDirections: () {},
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(HospitalDetailsSheet), findsOneWidget);
      expect(find.text('Clinic'), findsOneWidget);
    });
  });
}

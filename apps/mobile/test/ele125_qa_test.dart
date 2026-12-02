import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/home/presentation/trend_card.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/fake_app_services.dart';

/// ELE-125 QA: Home trend charts get a label on every point again, with no
/// value axis. Checked with the bundled fonts (what the phone draws, not Ahem)
/// inside the real TrendCard: no label touches the line (2.5 px stroke), a
/// marker (5 px radius plus 2 px stroke), the dashed WHO line or another label,
/// and none is clipped by the chart box or the card. First and last are always
/// kept, out-of-range points are kept when there is room, and labels never
/// shrink below the 393 x1.0 size.

const _ph = [7.4, 6.9, 8.1, 7.6, 7.0, 7.9, 7.3, 8.3, 6.8, 7.5, 7.2, 7.7];
const _conc = <double>[34, 12, 48, 22, 15, 60, 28, 9, 40, 18, 16, 55];

/// Visual half widths of what the painter draws.
const _strokeHalf = 2.5 / 2;
const _markerOuter = 5.0 + 2 / 2;

HistoryEntry _e(int i, {double? ph, double? conc}) => HistoryEntry(
  id: 'e$i',
  title: 'Assessment',
  result: 'Normal',
  resultBadge: 'normal',
  sourceId: 'e$i',
  createdAt: DateTime(2026, 9, 1 + i, 8),
  phLevel: ph,
  spermConcentration: conc,
);

/// Both cards as Home lays them out: page gutter on each side.
Future<void> _cards(
  WidgetTester tester, {
  int n = 0,
  required double width,
  required double scale,
  List<double>? ph,
  List<double>? conc,
}) async {
  final phs = ph ?? _ph.take(n).toList();
  final concs = conc ?? _conc.take(n).toList();
  tester.view.physicalSize = Size(width, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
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
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageGutter,
            vertical: 16,
          ),
          child: Builder(
            builder: (context) => Column(
              children: [
                TrendCard.ph(context, [
                  for (var i = 0; i < phs.length; i++) _e(i, ph: phs[i]),
                ]),
                const SizedBox(height: 16),
                TrendCard.concentration(context, [
                  for (var i = 0; i < concs.length; i++) _e(i, conc: concs[i]),
                ]),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

double _distToRect(Rect r, Offset p) {
  final dx = math.max(math.max(r.left - p.dx, 0.0), p.dx - r.right);
  final dy = math.max(math.max(r.top - p.dy, 0.0), p.dy - r.bottom);
  return math.sqrt(dx * dx + dy * dy);
}

/// Smallest distance from [r] to the polyline through [pts], sampled every
/// quarter px.
double _distToLine(Rect r, List<Offset> pts) {
  var best = double.infinity;
  for (var i = 0; i + 1 < pts.length; i++) {
    final n = math.max(1, ((pts[i + 1] - pts[i]).distance * 4).ceil());
    for (var k = 0; k <= n; k++) {
      best = math.min(
        best,
        _distToRect(r, Offset.lerp(pts[i], pts[i + 1], k / n)!),
      );
    }
  }
  return best;
}

class _Chart {
  _Chart(this.chart, this.card, this.size, this.layout, this.labels);

  final Rect chart;
  final Rect card;
  final Size size;
  final TrendChartLayout layout;

  /// Rendered labels: text, rect relative to the chart, paragraph.
  final List<(String, Rect, RenderParagraph)> labels;

  Set<int> get kept => {for (final l in layout.labels) l.index};
}

List<_Chart> _charts(WidgetTester tester) {
  final out = <_Chart>[];
  final charts = find.byType(TrendChart);
  for (var c = 0; c < charts.evaluate().length; c++) {
    final chart = charts.at(c);
    final rect = tester.getRect(chart);
    final card = tester.getRect(
      find.ancestor(of: chart, matching: find.byType(Container)).first,
    );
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
    final texts = find.descendant(of: chart, matching: find.byType(Text));
    out.add(
      _Chart(rect, card, rect.size, painter.layout(rect.size), [
        for (var i = 0; i < texts.evaluate().length; i++)
          (
            tester.widget<Text>(texts.at(i)).data!,
            tester.getRect(texts.at(i)).shift(-rect.topLeft),
            tester.renderObject<RenderParagraph>(
              find.descendant(of: texts.at(i), matching: find.byType(RichText)),
            ),
          ),
      ]),
    );
  }
  return out;
}

void _expectClear(_Chart c, double scale, String why) {
  final bounds = Offset.zero & c.size;
  final pts = c.layout.points;
  for (var i = 0; i < c.labels.length; i++) {
    final (text, r, p) = c.labels[i];
    final tag = '$why "$text" $r';

    // Whole and unclipped.
    expect(p.didExceedMaxLines, isFalse, reason: '$tag cut off');
    expect(
      p.size.width,
      greaterThanOrEqualTo(p.getMaxIntrinsicWidth(double.infinity) - 0.5),
      reason: '$tag squeezed',
    );
    expect(
      r.left >= -0.01 &&
          r.top >= -0.01 &&
          r.right <= bounds.right + 0.01 &&
          r.bottom <= bounds.bottom + 0.01,
      isTrue,
      reason: '$tag outside the chart box $bounds',
    );
    final global = r.shift(c.chart.topLeft);
    expect(
      c.card.deflate(1).contains(global.topLeft) &&
          c.card.deflate(1).contains(global.bottomRight),
      isTrue,
      reason: '$tag outside the card ${c.card}',
    );

    // Real size, never shrunk.
    expect(p.text.style?.fontSize ?? 11, 11, reason: tag);
    expect(p.textScaler.scale(11), closeTo(11 * scale, 0.01), reason: tag);

    // The painter measured what the Text draws.
    final placed = c.layout.labels.where((l) => l.text == text).map((l) {
      return (l.rect.topLeft - r.topLeft).distance;
    });
    expect(placed.any((d) => d < 0.5), isTrue, reason: '$tag not at layout');

    // Clear of everything drawn.
    for (var j = i + 1; j < c.labels.length; j++) {
      expect(
        r.inflate(1).overlaps(c.labels[j].$2),
        isFalse,
        reason: '$tag touches "${c.labels[j].$1}"',
      );
    }
    for (final m in pts) {
      expect(
        _distToRect(r, m),
        greaterThan(_markerOuter),
        reason: '$tag on the marker at $m',
      );
    }
    if (pts.length > 1) {
      expect(
        _distToLine(r, pts),
        greaterThan(_strokeHalf),
        reason: '$tag on the line',
      );
    }
    final band = c.layout.band;
    if (band != null) {
      expect(
        r.top - 0.5 < band.bottom && r.bottom + 0.5 > band.bottom,
        isFalse,
        reason: '$tag on the WHO line y=${band.bottom}',
      );
    }
  }
}

Future<void> _expectAllClear(
  WidgetTester tester,
  int n,
  double scale,
  String why,
) async {
  expect(tester.takeException(), isNull);
  // ELE-140 (D15): one result shows the first-result note, not a chart.
  if (n == 1) {
    expect(find.byType(TrendChart), findsNothing, reason: why);
    expect(
      find.text('Your trend appears after your next test.'),
      findsNWidgets(2),
      reason: why,
    );
    return;
  }
  final charts = _charts(tester);
  expect(charts, hasLength(2));
  for (final (k, c) in charts.indexed) {
    final kind = k == 0 ? 'pH' : 'conc';
    _expectClear(c, scale, '$why $kind');
    expect(c.kept, contains(0), reason: '$why $kind first kept');
    expect(c.kept, contains(n - 1), reason: '$why $kind last kept');
  }
}

void main() {
  setUpAll(loadBundledFonts);

  group('ELE-125 QA: labels clear at every size, bundled fonts', () {
    for (final width in [393.0, 320.0]) {
      for (final scale in [1.0, 1.5]) {
        for (final n in [1, 2, 5, 12]) {
          testWidgets('$n points ${width.toInt()} x$scale', (tester) async {
            await _cards(tester, n: n, width: width, scale: scale);
            await _expectAllClear(tester, n, scale, '$n/$width/$scale');
          });
        }
      }
    }
  });

  group('ELE-125 QA: which labels show', () {
    testWidgets('393 x1.0, 5 points: every point labelled in both cards', (
      tester,
    ) async {
      await _cards(tester, n: 5, width: 393, scale: 1);
      for (final c in _charts(tester)) {
        expect(c.kept, {0, 1, 2, 3, 4});
      }
    });

    for (final (width, scale) in [(393.0, 1.5), (320.0, 1.0), (320.0, 1.5)]) {
      testWidgets('${width.toInt()} x$scale, 5 points: first, last and '
          'out-of-range kept', (tester) async {
        await _cards(tester, n: 5, width: width, scale: scale);
        final charts = _charts(tester);
        // pH 6.9 and 7.0 are under 7.2; concentration 12 and 15 under 16.
        expect(charts[0].kept, containsAll([0, 1, 4]));
        expect(charts[1].kept, containsAll([0, 1, 4]));
      });
    }

    testWidgets('pH: dates on in-range first and middle, values elsewhere', (
      tester,
    ) async {
      await _cards(tester, n: 5, width: 393, scale: 1);
      final ph = _charts(tester)[0];
      final byIndex = {for (final l in ph.layout.labels) l.index: l.text};
      expect(byIndex[0], 'Sep 1');
      expect(byIndex[2], 'Sep 3', reason: 'middle of 5 is index 2');
      expect(byIndex[1], '6.9');
      expect(byIndex[3], '7.6');
      expect(byIndex[4], '7.0', reason: 'last shows its value');
    });

    testWidgets('pH: an out-of-range first point shows its value, not a date', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => TrendCard.ph(context, [
                _e(0, ph: 6.8),
                _e(1, ph: 7.5),
                _e(2, ph: 7.6),
              ]),
            ),
          ),
        ),
      );
      final ph = _charts(tester)[0];
      final byIndex = {for (final l in ph.layout.labels) l.index: l.text};
      expect(byIndex[0], '6.8');
      expect(byIndex[1], 'Sep 2');
      expect(byIndex[2], '7.6');
    });

    testWidgets('concentration: last label carries the unit', (tester) async {
      await _cards(tester, n: 5, width: 393, scale: 1);
      final c = _charts(tester)[1];
      final byIndex = {for (final l in c.layout.labels) l.index: l.text};
      expect(byIndex[4], '15M/mL');
      expect(byIndex[0], '34M');
    });

    testWidgets('no value axis: the WHO value is not drawn as chart text', (
      tester,
    ) async {
      await _cards(tester, n: 5, width: 393, scale: 1);
      final charts = _charts(tester);
      expect(charts[0].labels.map((l) => l.$1), isNot(contains('7.2')));
      expect(charts[1].labels.map((l) => l.$1), isNot(contains('16')));
      expect(charts[1].labels.map((l) => l.$1), isNot(contains('16M')));
    });
  });

  // Found by QA with random Home-sized series (2-5 whole values): about 1.6%
  // of charts lose their first or last label. A steep last segment blocks the
  // spot above the point and the WHO line or the chart floor blocks the spot
  // below, and the right edge stops the sideways shift.
  group('ELE-125 QA: first, last and out-of-range kept (F-14)', () {
    final cases = <(String, double, double, List<double>?, List<double>?, int)>[
      ('conc 67 78 69 32', 393, 1.0, null, [67, 78, 69, 32], 3),
      ('conc 23 78 33', 393, 1.5, null, [23, 78, 33], 2),
      ('conc 36 45 23', 393, 1.5, null, [36, 45, 23], 2),
      ('conc 37 52 25', 320, 1.0, null, [37, 52, 25], 2),
      (
        'pH 7.4 8.2 7.6 7.2 8.0 (first)',
        320,
        1.0,
        [7.4, 8.2, 7.6, 7.2, 8.0],
        null,
        0,
      ),
      // Out-of-range labels on 11-12 points that have no near spot and are
      // kept only by the fallback (found by QA in the F-14 re-verify: with the
      // fallback limited to first and last, these labels are dropped).
      (
        'conc 11 points, 3M (out of range)',
        320,
        1.5,
        null,
        [73, 83, 107, 88, 18, 111, 63, 3, 78, 3, 20],
        9,
      ),
      (
        'pH 12 points, 6.5 (out of range)',
        393,
        1.5,
        [6.4, 6.5, 6.0, 6.1, 6.7, 6.9, 6.7, 6.6, 8.0, 8.5, 7.1, 6.3],
        null,
        1,
      ),
      (
        'pH 12 points, 6.5 (out of range)',
        360,
        1.0,
        [6.8, 6.6, 6.2, 8.3, 5.9, 8.6, 5.9, 7.1, 5.8, 6.4, 6.5, 6.3],
        null,
        10,
      ),
      (
        'conc 12 points, 13M (out of range)',
        412,
        1.5,
        null,
        [109, 25, 103, 83, 78, 44, 104, 57, 119, 118, 13, 33],
        10,
      ),
    ];
    for (final (name, width, scale, ph, conc, index) in cases) {
      testWidgets('$name at ${width.toInt()} x$scale keeps label $index', (
        tester,
      ) async {
        await _cards(
          tester,
          width: width,
          scale: scale,
          ph: ph ?? const [7.4, 7.6],
          conc: conc ?? const [34, 40],
        );
        final c = _charts(tester)[ph != null ? 0 : 1];
        _expectClear(c, scale, name);
        expect(
          c.kept,
          contains(index),
          reason: '$name: label $index dropped, kept ${c.kept}',
        );
      });
    }
  });

  group('ELE-125 QA: Home itself', () {
    for (final (width, scale) in [(393.0, 1.0), (320.0, 1.5)]) {
      testWidgets('Home ${width.toInt()} x$scale with 5 tests: labels clear', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        // Newest first, as the repository delivers them.
        final entries = [
          for (var i = 4; i >= 0; i--) _e(i, ph: _ph[i], conc: _conc[i]),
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
            home: HomePage(
              historyStream: () => Stream.value(entries),
              fillMetrics: (e) async => e,
              userName: 'Username',
              clock: () => DateTime(2026, 9, 6, 9),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        await _expectAllClear(tester, 5, scale, 'home $width/$scale');
      });
    }
  });

  group('ELE-125 QA: fuzz, QA seeds (F-14 re-verify)', _fuzz);
}

// F-14 re-verify with QA's own seeds and ranges (wider than the Frontend
// fuzz: pH 5.8-9.2, concentration 0-120, 1-12 points, four phone widths),
// rendered in the real cards. First and last labels are always kept, every
// label is clear of everything drawn and unclipped, out-of-range labels are
// kept on Home-sized data (1-5 points), and a label that took the fallback
// spot still reads as its point's: it overlaps the point's column (within the
// label gap) and sits at most 36 px from the point. At the first QA re-run
// (2d8009e) 14 labels in 800 charts used the fallback, the farthest 29.9 px
// away, and no out-of-range label was dropped at any size.
void _fuzz() {
  for (final width in [320.0, 360.0, 393.0, 412.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('QA seeds ${width.toInt()} x$scale', (tester) async {
        final rng = math.Random(9125 + width.toInt() * 3 + (scale * 7).toInt());
        for (var run = 0; run < 50; run++) {
          final n = run % 3 != 0 ? 1 + rng.nextInt(5) : 1 + rng.nextInt(12);
          final ph = [for (var i = 0; i < n; i++) (58 + rng.nextInt(35)) / 10];
          final conc = [
            for (var i = 0; i < n; i++) rng.nextInt(121).toDouble(),
          ];
          final why = 'pH $ph conc $conc ${width.toInt()} x$scale';
          await _cards(tester, width: width, scale: scale, ph: ph, conc: conc);
          await _expectAllClear(tester, n, scale, why);
          for (final (k, c) in _charts(tester).indexed) {
            final values = k == 0 ? ph : conc;
            final lo = k == 0 ? 7.2 : 16.0;
            if (n <= 5) {
              for (var i = 0; i < n; i++) {
                if (values[i] < lo) {
                  expect(c.kept, contains(i), reason: '$why out-of-range $i');
                }
              }
            }
            for (final l in c.layout.labels) {
              final p = c.layout.points[l.index];
              expect(
                _distToRect(l.rect, p),
                lessThanOrEqualTo(36),
                reason: '$why label ${l.index} far from its point',
              );
              expect(
                p.dx >= l.rect.left - 8 && p.dx <= l.rect.right + 8,
                isTrue,
                reason: '$why label ${l.index} out of its column',
              );
            }
          }
        }
      });
    }
  }
}

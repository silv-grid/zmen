import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/fake_app_services.dart';

/// ELE-123: at 393 x1.0 the Sperm Concentration title must not end a few px
/// from its value. Home.png (402 px wide, scale 402/393) leaves 55 px between
/// the title text and the "34 M/mL" value, about 54 logical px. The PNG sets
/// its type about 20% smaller than the 15 px ELE-120 keeps, so with the title
/// at full size the gap cannot reach 54 beside the value and the pill; the
/// pill drops below instead. The floor below is the 30 px the issue names.
const _minGap = 30.0;

Future<void> _home(WidgetTester tester, double width, double scale) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final entry = HistoryEntry(
    id: 'a',
    title: 'Assessment',
    result: 'Normal',
    resultBadge: 'normal',
    sourceId: 'a',
    createdAt: DateTime(2026, 10, 1, 8),
    phLevel: 7.4,
    spermConcentration: 34,
  );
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
        historyStream: () => Stream.value([entry]),
        fillMetrics: (e) async => e,
        userName: 'Username',
        clock: () => DateTime(2026, 10, 1, 9),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

double _glyphRight(WidgetTester tester, String text) {
  final f = find.text(text);
  final box = tester.getRect(f);
  final p = tester.renderObject<RenderParagraph>(f);
  final boxes = p.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: text.length),
  );
  return box.left + boxes.map((b) => b.right).reduce((a, b) => a > b ? a : b);
}

void main() {
  setUpAll(loadBundledFonts);

  testWidgets('393 x1.0: title ends at least $_minGap px before the value', (
    tester,
  ) async {
    await _home(tester, 393, 1.0);
    for (final entry in {
      'pH Level Trend': '7.4',
      'Sperm Concentration': '34 M/mL',
    }.entries) {
      final gap =
          tester.getRect(find.text(entry.value).first).left -
          _glyphRight(tester, entry.key);
      // ignore: avoid_print
      print('ELE123 393 x1.0 "${entry.key}" title-to-value gap $gap px');
      expect(gap, greaterThanOrEqualTo(_minGap), reason: entry.key);
    }
  });
}

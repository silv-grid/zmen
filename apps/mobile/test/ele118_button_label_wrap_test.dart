import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/text_lines.dart';

/// ELE-118: a facility card's button labels never break inside a word.
void main() {
  setUpAll(loadBundledFonts);

  for (final c in [
    (width: 320.0, scale: 1.0),
    (width: 320.0, scale: 1.5),
    (width: 393.0, scale: 1.0),
  ]) {
    testWidgets('Call and Directions are single words on one line at '
        '${c.width} x${c.scale}', (tester) async {
      tester.view.physicalSize = Size(c.width, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(c.scale)),
            child: child!,
          ),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: HospitalCard(
                name: 'Hospital',
                distanceLabel: '1.2 km',
                categoryLabel: 'Hospital',
                typeIcon: Icons.local_hospital_outlined,
                phone: '+10000000',
                onCall: () {},
                onDirections: () {},
              ),
            ),
          ),
        ),
      );
      for (final label in ['Call', 'Directions']) {
        final render = tester.renderObject<RenderParagraph>(find.text(label));
        expect(lineCount(render), 1, reason: '$label wrapped');
      }
    });
  }
}

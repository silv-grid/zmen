import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';

import 'helpers/fake_app_services.dart';

/// ELE-119 QA: the same History card under the Ahem test font (bundled fonts
/// not loaded; Ahem is wider than the real fonts). No overflow at 320 and 393
/// x1.0, with and without stored metrics.
void main() {
  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0]) {
      for (final bare in [false, true]) {
        testWidgets('Ahem $width x$scale bare=$bare: no overflow', (
          tester,
        ) async {
          tester.view.physicalSize = Size(width, 4000);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          final entry = HistoryEntry(
            id: 'a',
            title: 'Assessment',
            result: 'Normal',
            resultBadge: 'normal',
            sourceId: 'a',
            createdAt: DateTime(2026, 10, 1, 9, 14),
            phLevel: bare ? null : 7.4,
            spermConcentration: bare ? null : 42,
            viscosity: bare ? null : 55,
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
              home: HistoryPage(
                historyStream: () => Stream.value([entry]),
                fillMetrics: (e) async => e,
                clock: () => DateTime(2026, 10, 1, 9, 30),
              ),
            ),
          );
          await tester.pump();
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.text('Viscosity'), findsOneWidget);
        });
      }
    }
  }
}

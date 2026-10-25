import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/main_shell.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'package:zmen_mobile/features/history/presentation/history_detail_page.dart';

import 'helpers/fake_app_services.dart';

final _bphEntry = HistoryEntry(
  id: 'bph',
  title: 'ZMEN PRO Assessment',
  result: 'BPH',
  resultBadge: 'high',
  sourceId: 'bph-assessment',
  createdAt: DateTime(2026, 9, 29, 20, 2),
  phLevel: 8.4,
  spermConcentration: 9,
  viscosity: 40,
);

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets(
    'History -> View report -> Find Nearby Urologists opens Care on Urology',
    (tester) async {
      tester.view.physicalSize = const Size(393, 2200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repository = FakeProAssessmentRepository(
        history: [_bphEntry],
        assessments: {
          'bph-assessment': {
            'classificationResult': 'BPH',
            'phLevel': 8.4,
            'spermConcentration': 9,
            'viscosity': 40,
          },
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => withFakeServices(
            child ?? const SizedBox.shrink(),
            assessments: repository,
          ),
          home: const MainShell(),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('History').last);
      await tester.pump();
      await tester.pump();

      await _tapVisible(tester, find.text('View report'));
      expect(find.byType(HistoryDetailPage), findsOneWidget);
      await tester.pump();

      await _tapVisible(tester, find.text('Find Nearby Urologists & Clinics'));
      // Gate status check, position fix, then the facility fetch.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.byType(FindHospitalPage), findsOneWidget);
      final chips = {
        for (final c in tester.widgetList<AppChip>(find.byType(AppChip)))
          if (c.selected != null) c.label: c.selected!,
      };
      expect(chips, {
        'All Nearby': false,
        'Urology': true,
        'General Hospital': false,
        'Fertility': false,
      });
    },
  );
}

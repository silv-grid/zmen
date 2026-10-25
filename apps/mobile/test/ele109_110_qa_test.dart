import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/main_shell.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'package:zmen_mobile/features/history/presentation/history_detail_page.dart';
import 'package:zmen_mobile/features/test/domain/test_flow_state.dart';
import 'package:zmen_mobile/features/test/presentation/test_result_page.dart';

import 'helpers/fake_app_services.dart';

/// ELE-109 / ELE-110 QA: the Care tab is Find a Hospital, kept between visits,
/// and every entry point selects it.

/// Counts calls; the first [failFirst] calls fail, and with [gate] set every
/// call waits on it.
class _Repo implements FacilityRepository {
  _Repo({this.failFirst = 0, this.gate});

  final _inner = FakeFacilityRepository();
  final int failFirst;
  final Completer<void>? gate;
  int calls = 0;

  @override
  Future<List<Facility>> findNearby(FacilityQuery query) async {
    calls++;
    if (calls <= failFirst) {
      throw const FacilityException(FacilityErrorKind.network, 't');
    }
    await gate?.future;
    return _inner.findNearby(query);
  }
}

final _rootKey = GlobalKey<NavigatorState>();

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

Future<void> _pumpShell(
  WidgetTester tester,
  _Repo repo, {
  FakeProAssessmentRepository? assessments,
}) async {
  tester.view.physicalSize = const Size(393, 1500);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: _rootKey,
      theme: AppTheme.light,
      builder: (context, child) => withFakeServices(
        child ?? const SizedBox.shrink(),
        repository: repo,
        assessments: assessments,
      ),
      home: const MainShell(),
    ),
  );
  await tester.pump();
}

/// For tabs that shimmer: pumpAndSettle would never finish.
Future<void> _tapTabPump(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(BottomNav), matching: find.text(label)),
  );
  await tester.pump(const Duration(milliseconds: 100));
}

int _tab(WidgetTester tester) =>
    tester.widget<BottomNav>(find.byType(BottomNav)).currentIndex;

Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(BottomNav), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

String _selectedChip(WidgetTester tester) => tester
    .widgetList<AppChip>(find.byType(AppChip))
    .singleWhere((c) => c.selected == true)
    .label;

Future<void> _pushBphResult(WidgetTester tester) async {
  _rootKey.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => TestResultPage(
        flowState: TestFlowState(
          phLevel: 6.8,
          spermConcentration: 12,
          viscosity: 45,
        ),
        classificationResult: 'BPH',
        date: DateTime(2026, 10, 1),
        facilityRepository: FakeFacilityRepository(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapFind(WidgetTester tester, {bool settle = true}) async {
  final label = find.text('Find Nearby Urologists & Clinics');
  await tester.ensureVisible(label);
  await tester.pump();
  await tester.tap(label);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  group('ELE-109 Care tab', () {
    testWidgets('a failed first load is not retried by leaving and returning', (
      tester,
    ) async {
      final repo = _Repo(failFirst: 99);
      await _pumpShell(tester, repo);
      await _tapTab(tester, 'Care');
      expect(repo.calls, 1);
      expect(find.byKey(const Key('facility-error-card')), findsOneWidget);

      await _tapTab(tester, 'Home');
      await _tapTab(tester, 'Care');
      expect(repo.calls, 1);
      expect(find.byKey(const Key('facility-error-card')), findsOneWidget);
    });

    testWidgets('typed search text survives a tab switch', (tester) async {
      final repo = _Repo();
      await _pumpShell(tester, repo);
      await _tapTab(tester, 'Care');
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
      await _tapTab(tester, 'History');
      await _tapTab(tester, 'Care');
      expect(find.text('zzz'), findsOneWidget);
      expect(repo.calls, 1);
    });

    testWidgets('Home Consult a Doctor selects Care with no back arrow', (
      tester,
    ) async {
      final repo = _Repo();
      await _pumpShell(tester, repo);
      await tester.tap(find.text('Consult a Doctor'));
      await tester.pumpAndSettle();
      expect(_tab(tester), 2);
      expect(find.byType(FindHospitalPage), findsOneWidget);
      expect(find.byTooltip('Back'), findsNothing);
      expect(find.byType(BackButton), findsNothing);
    });
  });

  group('ELE-110 entry points', () {
    testWidgets('Settings row twice in a row: one page, one fetch', (
      tester,
    ) async {
      final repo = _Repo();
      await _pumpShell(tester, repo);
      for (var i = 0; i < 2; i++) {
        await _tapTab(tester, 'Settings');
        await tester.tap(find.text('Find a Hospital & Clinics'));
        await tester.pumpAndSettle();
        expect(_tab(tester), 2);
        expect(
          find.byType(FindHospitalPage, skipOffstage: false),
          findsOneWidget,
        );
      }
      expect(repo.calls, 1);
    });

    testWidgets('Settings row keeps the chip and search the user set', (
      tester,
    ) async {
      final repo = _Repo();
      await _pumpShell(tester, repo);
      await _tapTab(tester, 'Care');
      await tester.tap(find.text('Urology').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'abc');
      await tester.pumpAndSettle();
      await _tapTab(tester, 'Settings');
      await tester.tap(find.text('Find a Hospital & Clinics'));
      await tester.pumpAndSettle();
      expect(_selectedChip(tester), 'Urology');
      expect(find.text('abc'), findsOneWidget);
      expect(repo.calls, 1);
    });

    testWidgets('a filter request while Care is mid-load applies once the '
        'single fetch completes', (tester) async {
      final gate = Completer<void>();
      final repo = _Repo(gate: gate);
      await _pumpShell(tester, repo);
      await _tapTabPump(tester, 'Care');
      await tester.pump(const Duration(milliseconds: 100));
      expect(repo.calls, 1);
      await _tapTabPump(tester, 'Home');

      await _pushBphResult(tester);
      await _tapFind(tester, settle: false);
      expect(_tab(tester), 2);
      expect(_selectedChip(tester), 'Urology');

      gate.complete();
      await tester.pumpAndSettle();
      expect(repo.calls, 1);
      expect(_selectedChip(tester), 'Urology');
      expect(
        find.byType(FindHospitalPage, skipOffstage: false),
        findsOneWidget,
      );
    });

    testWidgets('a request clears typed search so the chip is not hidden', (
      tester,
    ) async {
      final repo = _Repo();
      await _pumpShell(tester, repo);
      await _tapTab(tester, 'Care');
      await tester.enterText(find.byType(TextField), 'qqq');
      await tester.pumpAndSettle();
      await _tapTab(tester, 'Home');
      await _pushBphResult(tester);
      await _tapFind(tester);
      expect(find.text('qqq'), findsNothing);
      expect(_selectedChip(tester), 'Urology');
      expect(repo.calls, 1);
    });

    testWidgets('result opened from History: Find goes to Care, History keeps '
        'its detail', (tester) async {
      final repo = _Repo();
      final assessments = FakeProAssessmentRepository(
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
      await _pumpShell(tester, repo, assessments: assessments);
      await _tapTab(tester, 'Care');
      await _tapTab(tester, 'History');
      await tester.ensureVisible(find.text('View report'));
      await tester.pump();
      await tester.tap(find.text('View report'));
      await tester.pumpAndSettle();
      expect(find.byType(HistoryDetailPage), findsOneWidget);
      // The report's own nearest-clinic lookup uses the same repository.
      final calls = repo.calls;

      await _tapFind(tester);

      expect(_tab(tester), 2);
      expect(_selectedChip(tester), 'Urology');
      expect(repo.calls, calls);
      expect(
        find.byType(FindHospitalPage, skipOffstage: false),
        findsOneWidget,
      );

      // Observed behaviour: the detail stays on the History tab's stack.
      await _tapTab(tester, 'History');
      expect(find.byType(HistoryDetailPage), findsOneWidget);
      // Back from it still reaches the History list.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(HistoryDetailPage), findsNothing);
      expect(_tab(tester), 1);
    });
  });
}

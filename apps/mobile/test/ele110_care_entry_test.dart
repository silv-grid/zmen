import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/main_shell.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'package:zmen_mobile/features/test/domain/test_flow_state.dart';
import 'package:zmen_mobile/features/test/presentation/test_result_page.dart';

import 'helpers/fake_app_services.dart';

/// ELE-110: every Find a Hospital entry point selects the Care tab instead of
/// pushing a second copy of the page.
class _CountingRepo implements FacilityRepository {
  final _inner = FakeFacilityRepository();
  int calls = 0;

  @override
  Future<List<Facility>> findNearby(FacilityQuery query) {
    calls++;
    return _inner.findNearby(query);
  }
}

final _rootKey = GlobalKey<NavigatorState>();

Future<void> _pumpShell(WidgetTester tester, _CountingRepo repo) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: _rootKey,
      theme: AppTheme.light,
      builder: (context, child) =>
          withFakeServices(child ?? const SizedBox.shrink(), repository: repo),
      home: const MainShell(),
    ),
  );
  await tester.pump();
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

/// The result page over the shell, as the test flow leaves it.
Future<void> _pushResult(
  WidgetTester tester, {
  required String result,
  required double ph,
  required double concentration,
}) async {
  _rootKey.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => TestResultPage(
        flowState: TestFlowState(
          phLevel: ph,
          spermConcentration: concentration,
          viscosity: 45,
        ),
        classificationResult: result,
        date: DateTime(2026, 10, 1),
        // Its own nearest-clinic lookup stays off the Care tab's counter.
        facilityRepository: FakeFacilityRepository(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapFind(WidgetTester tester) async {
  final label = find.text('Find Nearby Urologists & Clinics');
  await tester.scrollUntilVisible(
    label,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(label);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Settings row selects the loaded Care tab, no second page, '
      'no new facility call', (tester) async {
    final repo = _CountingRepo();
    await _pumpShell(tester, repo);
    await _tapTab(tester, 'Care');
    final callsAfterCare = repo.calls;
    expect(callsAfterCare, greaterThan(0));
    await _tapTab(tester, 'Settings');

    await tester.tap(find.text('Find a Hospital & Clinics'));
    await tester.pumpAndSettle();

    expect(_tab(tester), 2);
    expect(find.byType(FindHospitalPage), findsOneWidget);
    expect(find.byType(FindHospitalPage, skipOffstage: false), findsOneWidget);
    expect(repo.calls, callsAfterCare);
  });

  testWidgets('Settings row works when Care was never opened', (tester) async {
    final repo = _CountingRepo();
    await _pumpShell(tester, repo);
    await _tapTab(tester, 'Settings');
    await tester.tap(find.text('Find a Hospital & Clinics'));
    await tester.pumpAndSettle();
    expect(_tab(tester), 2);
    expect(find.byType(FindHospitalPage, skipOffstage: false), findsOneWidget);
  });

  testWidgets('BPH result: flow popped, Care tab on Urology, no stacking', (
    tester,
  ) async {
    final repo = _CountingRepo();
    await _pumpShell(tester, repo);
    for (var i = 0; i < 2; i++) {
      await _pushResult(tester, result: 'BPH', ph: 6.8, concentration: 12);
      await _tapFind(tester);
      expect(find.byType(TestResultPage), findsNothing);
      expect(_tab(tester), 2);
      expect(_selectedChip(tester), 'Urology');
      expect(
        find.byType(FindHospitalPage, skipOffstage: false),
        findsOneWidget,
      );
    }
    // Back from Care goes Home, as for the other tabs.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_tab(tester), 0);
  });

  testWidgets('low concentration result selects Fertility on a loaded Care '
      'tab without refetching', (tester) async {
    final repo = _CountingRepo();
    await _pumpShell(tester, repo);
    await _tapTab(tester, 'Care');
    final calls = repo.calls;
    await _tapTab(tester, 'Home');

    await _pushResult(tester, result: 'Normal', ph: 7.4, concentration: 12);
    await _tapFind(tester);

    expect(_tab(tester), 2);
    expect(_selectedChip(tester), 'Fertility');
    expect(repo.calls, calls);
  });

  testWidgets('a second shell mounted after the first is gone gets the calls', (
    tester,
  ) async {
    final repo = _CountingRepo();
    await _pumpShell(tester, repo);
    await tester.pumpWidget(const SizedBox());
    await _pumpShell(tester, repo);

    await _tapTab(tester, 'Settings');
    await tester.tap(find.text('Find a Hospital & Clinics'));
    await tester.pumpAndSettle();

    expect(_tab(tester), 2);
    expect(find.byType(FindHospitalPage), findsOneWidget);
  });

  testWidgets('openCare with no mounted shell asserts in debug', (
    tester,
  ) async {
    expect(() => MainShell.openCare(), throwsAssertionError);
  });
}

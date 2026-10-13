import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/services/app_services.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/history/presentation/history_detail_page.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/test/domain/test_flow_state.dart';
import 'package:zmen_mobile/features/test/presentation/finished_test_page.dart';

import 'helpers/fake_app_services.dart';

/// Counts the calls that must happen once per page, however often the
/// AppServices above the page is replaced (ELE-81 moved them from initState to
/// didChangeDependencies behind once-only guards).
class _CountingRepository extends FakeProAssessmentRepository {
  _CountingRepository({super.history, super.assessments});

  int saves = 0;
  int watches = 0;
  int reads = 0;

  @override
  Future<void> save({
    required String classificationResult,
    required double phLevel,
    required double spermConcentration,
    required double? viscosity,
    required int abnormalCount,
    required List<String> abnormalParameters,
  }) {
    saves++;
    return super.save(
      classificationResult: classificationResult,
      phLevel: phLevel,
      spermConcentration: spermConcentration,
      viscosity: viscosity,
      abnormalCount: abnormalCount,
      abnormalParameters: abnormalParameters,
    );
  }

  @override
  Stream<List<HistoryEntry>> watchHistory({int limit = 20}) {
    watches++;
    return super.watchHistory(limit: limit);
  }

  @override
  Future<Map<String, dynamic>?> getAssessment(String id) {
    reads++;
    return super.getAssessment(id);
  }
}

final _entry = HistoryEntry(
  id: 'e1',
  title: 'ZMEN PRO Assessment',
  result: 'Normal',
  resultBadge: 'low',
  sourceId: 'a1',
  createdAt: DateTime(2026, 9, 29, 20, 2),
  phLevel: 7.6,
  spermConcentration: 30,
  viscosity: 20,
);

/// Hosts [child] under an AppServices that is replaced by a new instance (same
/// repository, new launcher) every time [bump] runs. `updateShouldNotify` is
/// then true, so every dependent gets `didChangeDependencies` again.
class _Host extends StatefulWidget {
  const _Host({required this.repository, required this.child});

  final _CountingRepository repository;
  final Widget child;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  int _generation = 0;

  void bump() => setState(() => _generation++);

  @override
  Widget build(BuildContext context) {
    final generation = _generation;
    return withFakeServices(
      widget.child,
      assessments: widget.repository,
      uriLauncher: (uri) async => generation >= 0,
    );
  }
}

Future<void> _pumpHosted(
  WidgetTester tester,
  _CountingRepository repository,
  Widget page,
) async {
  tester.view.physicalSize = const Size(393, 2200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: _Host(repository: repository, child: page),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> _replaceServices(WidgetTester tester) async {
  tester.state<_HostState>(find.byType(_Host)).bump();
  await tester.pump();
  await tester.pump();
}

void main() {
  group('ELE-81 once-only guards survive an AppServices replacement', () {
    testWidgets('FinishedTestPage saves exactly once', (tester) async {
      final repository = _CountingRepository();
      await _pumpHosted(
        tester,
        repository,
        FinishedTestPage(
          flowState: TestFlowState(phLevel: 7.5, spermConcentration: 20),
          classificationResult: 'Normal',
        ),
      );
      expect(repository.saves, 1);

      await _replaceServices(tester);
      await _replaceServices(tester);

      expect(repository.saves, 1);
      expect(repository.saved, hasLength(1));
    });

    testWidgets('HomePage subscribes to the history once', (tester) async {
      final repository = _CountingRepository(history: [_entry]);
      await _pumpHosted(tester, repository, const HomePage());
      expect(repository.watches, 1);

      await _replaceServices(tester);
      await _replaceServices(tester);

      expect(repository.watches, 1);
    });

    testWidgets('HistoryPage subscribes to the history once', (tester) async {
      final repository = _CountingRepository(history: [_entry]);
      await _pumpHosted(tester, repository, const HistoryPage());
      expect(repository.watches, 1);

      await _replaceServices(tester);
      await _replaceServices(tester);

      expect(repository.watches, 1);
    });

    testWidgets('HistoryDetailPage reads the assessment once', (tester) async {
      final repository = _CountingRepository(
        assessments: {
          'a1': {
            'classificationResult': 'Normal',
            'phLevel': 7.6,
            'spermConcentration': 30,
            'viscosity': 20,
          },
        },
      );
      await _pumpHosted(tester, repository, HistoryDetailPage(entry: _entry));
      expect(repository.reads, 1);

      await _replaceServices(tester);
      await _replaceServices(tester);

      expect(repository.reads, 1);
      // Let the report's arrival animation finish.
      await tester.pump(const Duration(seconds: 2));
    });
  });

  group('ELE-81 provides the repository from AppServices', () {
    testWidgets('a page without AppServices fails instead of falling back', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const HistoryPage()),
      );
      expect(tester.takeException(), isAssertionError);
    });

    testWidgets('AppServices carries the repository it was given', (
      tester,
    ) async {
      final repository = _CountingRepository();
      late AppServices services;
      await tester.pumpWidget(
        withFakeServices(
          Builder(
            builder: (context) {
              services = AppServices.of(context);
              return const SizedBox.shrink();
            },
          ),
          assessments: repository,
        ),
      );
      expect(identical(services.assessmentRepository, repository), isTrue);
    });
  });
}

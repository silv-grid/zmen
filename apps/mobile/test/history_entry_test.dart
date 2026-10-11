import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/data/repositories/pro_assessment_repository.dart';

void main() {
  group('ProAssessmentRepository.historyData', () {
    Map<String, dynamic> build({double? viscosity}) =>
        ProAssessmentRepository.historyData(
          classificationResult: 'Normal',
          phLevel: 7.2,
          spermConcentration: 61,
          viscosity: viscosity,
          sourceId: 'a1',
        );

    test('carries the three metric values', () {
      final data = build(viscosity: 45);
      expect(data['phLevel'], 7.2);
      expect(data['spermConcentration'], 61.0);
      expect(data['viscosity'], 45.0);
    });

    test('a skipped viscosity is an explicit null, not zero or missing', () {
      final data = build();
      expect(data.containsKey('viscosity'), isTrue);
      expect(data['viscosity'], isNull);
    });

    test('keeps the existing history fields', () {
      final data = build(viscosity: 45);
      expect(data['entryType'], 'pro_assessment');
      expect(data['title'], 'ZMEN PRO Assessment');
      expect(data['result'], 'Normal');
      expect(data['resultBadge'], 'low');
      expect(data['sourceCollection'], 'pro_assessments');
      expect(data['sourceId'], 'a1');
    });
  });

  group('HistoryEntry.fromData', () {
    test('parses the metric fields, accepting Firestore integers', () {
      final e = HistoryEntry.fromData('h1', {
        'title': 'ZMEN PRO Assessment',
        'result': 'Normal',
        'resultBadge': 'low',
        'sourceId': 'a1',
        'phLevel': 7,
        'spermConcentration': 61.5,
        'viscosity': 45,
      });
      expect(e.phLevel, 7.0);
      expect(e.spermConcentration, 61.5);
      expect(e.viscosity, 45.0);
      expect(e.hasMetrics, isTrue);
    });

    test('an old entry without the fields still parses', () {
      final e = HistoryEntry.fromData('h1', {
        'title': 'ZMEN PRO Assessment',
        'result': 'Normal',
        'resultBadge': 'low',
        'sourceId': 'a1',
      });
      expect(e.id, 'h1');
      expect(e.sourceId, 'a1');
      expect(e.phLevel, isNull);
      expect(e.spermConcentration, isNull);
      expect(e.viscosity, isNull);
      expect(e.hasMetrics, isFalse);
    });

    test('a skipped viscosity does not make an entry need the fallback', () {
      final e = HistoryEntry.fromData('h1', {
        'sourceId': 'a1',
        'phLevel': 7.2,
        'spermConcentration': 61.0,
        'viscosity': null,
      });
      expect(e.hasMetrics, isTrue);
      expect(e.viscosity, isNull);
    });
  });

  group('HistoryEntry.mergeAssessment', () {
    const old = HistoryEntry(
      id: 'h1',
      title: 'ZMEN PRO Assessment',
      result: 'Normal',
      resultBadge: 'low',
      sourceId: 'a1',
      createdAt: null,
    );

    test('fills the metrics from the assessment document', () {
      final e = old.mergeAssessment({
        'phLevel': 7,
        'spermConcentration': 61.0,
        'viscosity': null,
      });
      expect(e.phLevel, 7.0);
      expect(e.spermConcentration, 61.0);
      expect(e.viscosity, isNull);
      expect(e.id, 'h1');
      expect(e.sourceId, 'a1');
      expect(e.result, 'Normal');
    });

    test('returns the entry unchanged when the assessment is missing', () {
      expect(identical(old.mergeAssessment(null), old), isTrue);
    });

    test('never overwrites values the entry already has', () {
      const full = HistoryEntry(
        id: 'h2',
        title: 't',
        result: 'Normal',
        resultBadge: 'low',
        sourceId: 'a2',
        createdAt: null,
        phLevel: 7.5,
        spermConcentration: 70,
        viscosity: 40,
      );
      expect(identical(full.mergeAssessment({'phLevel': 6.0}), full), isTrue);
    });
  });
}

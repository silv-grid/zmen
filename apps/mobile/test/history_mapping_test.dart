import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/features/test/domain/test_flow_state.dart';

void main() {
  group('TestFlowState.fromAssessment', () {
    test('restores the measured values from a stored assessment', () {
      final state = TestFlowState.fromAssessment({
        'classificationResult': 'Normal',
        'phLevel': 7.2,
        'spermConcentration': 61,
        'viscosity': 45,
      });

      expect(state.phLevel, 7.2);
      expect(state.spermConcentration, 61);
      expect(state.viscosity, 45);
    });

    test('a skipped viscosity comes back as null, not zero', () {
      // Saved as null so the reopened report shows n/a — a stored 0 would be
      // indistinguishable from a genuine reading.
      final state = TestFlowState.fromAssessment({
        'phLevel': 7.2,
        'spermConcentration': 61,
        'viscosity': null,
      });

      expect(state.viscosity, isNull);
    });

    test('accepts Firestore integers where doubles were written', () {
      // Firestore returns whole-number doubles as ints on some platforms.
      final state = TestFlowState.fromAssessment({
        'phLevel': 7,
        'spermConcentration': 16,
      });

      expect(state.phLevel, isA<double>());
      expect(state.spermConcentration, 16.0);
    });

    test('images are never restored, since they are never stored', () {
      final state = TestFlowState.fromAssessment({'phLevel': 7.2});

      expect(state.phImage, isNull);
      expect(state.semenImage, isNull);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/features/test/domain/test_flow_state.dart';

void main() {
  group('TestFlowState', () {
    test('carries earlier phases forward when a later phase is added', () {
      final afterPh = TestFlowState(phLevel: 7.2);
      final afterSemen = afterPh.copyWith(spermConcentration: 61);

      // The pH result must survive step two, so a failure at the viscosity
      // step never costs the user the scans they already took.
      expect(afterSemen.phLevel, 7.2);
      expect(afterSemen.spermConcentration, 61);
    });

    test('viscosity stays null when the optional phase is skipped', () {
      final state = TestFlowState(
        phLevel: 7.2,
      ).copyWith(spermConcentration: 61);

      expect(state.viscosity, isNull);
    });

    test('copyWith leaves untouched fields alone', () {
      final state = TestFlowState(
        phLevel: 7.2,
        spermConcentration: 61,
        viscosity: 45,
      ).copyWith(viscosity: 80);

      expect(state.viscosity, 80);
      expect(state.phLevel, 7.2);
      expect(state.spermConcentration, 61);
    });
  });
}

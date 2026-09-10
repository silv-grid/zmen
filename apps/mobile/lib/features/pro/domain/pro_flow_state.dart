import 'dart:io';

/// Carries results between the four PRO screens so a dropped request at
/// step 3 (predict) does not force the user to redo steps 1-2
/// (docs/USER_FLOWS.md, Flow 3).
class ProFlowState {
  ProFlowState({
    this.phImage,
    this.phLevel,
    this.semenImage,
    this.spermConcentration,
    this.viscosity,
  });

  final File? phImage;
  final double? phLevel;
  final File? semenImage;
  final double? spermConcentration;
  final double? viscosity;

  ProFlowState copyWith({
    File? phImage,
    double? phLevel,
    File? semenImage,
    double? spermConcentration,
    double? viscosity,
  }) => ProFlowState(
    phImage: phImage ?? this.phImage,
    phLevel: phLevel ?? this.phLevel,
    semenImage: semenImage ?? this.semenImage,
    spermConcentration: spermConcentration ?? this.spermConcentration,
    viscosity: viscosity ?? this.viscosity,
  );
}

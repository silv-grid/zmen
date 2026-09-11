import 'package:cross_file/cross_file.dart';

/// Carries results between the test phases so a dropped request at the
/// viscosity step does not force the user to redo the pH and semen phases
/// (docs/USER_FLOWS.md). Images are [XFile] rather than `dart:io File` so this
/// works on Flutter Web, where there is no filesystem.
class TestFlowState {
  TestFlowState({
    this.phImage,
    this.phLevel,
    this.semenImage,
    this.spermConcentration,
    this.viscosity,
  });

  final XFile? phImage;
  final double? phLevel;
  final XFile? semenImage;
  final double? spermConcentration;

  /// Null when the user skipped the optional viscosity phase.
  final double? viscosity;

  TestFlowState copyWith({
    XFile? phImage,
    double? phLevel,
    XFile? semenImage,
    double? spermConcentration,
    double? viscosity,
  }) => TestFlowState(
    phImage: phImage ?? this.phImage,
    phLevel: phLevel ?? this.phLevel,
    semenImage: semenImage ?? this.semenImage,
    spermConcentration: spermConcentration ?? this.spermConcentration,
    viscosity: viscosity ?? this.viscosity,
  );
}

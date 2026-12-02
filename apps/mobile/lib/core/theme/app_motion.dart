import 'package:flutter/material.dart';

/// Motion tokens.
///
/// This is an Operate surface: motion explains state and acknowledges actions,
/// it does not perform. Three moments earn animation — the progress bar
/// advancing between test phases, a captured photo arriving, and the verdict
/// on the report. Everything else uses the platform's own route transitions.
/// A looping loading shimmer is also allowed; it stops under reduced motion.
///
/// Every value here must be read through [scale] or [isReduced] so the
/// system's "Remove animations" / "Reduce Motion" setting is honoured, which
/// both Material and the HIG require.
abstract final class AppMotion {
  /// Immediate acknowledgment of a press or toggle.
  static const feedback = Duration(milliseconds: 120);

  /// A routine state change: a value moving, a control settling.
  static const state = Duration(milliseconds: 260);

  /// A layout or view change the eye needs to follow.
  static const transition = Duration(milliseconds: 380);

  /// The one authored arrival — the report's verdict.
  static const focal = Duration(milliseconds: 520);

  /// Confident deceleration: fast out of the gate, settling without bounce.
  /// Material's emphasised-decelerate shape, expressed as a cubic.
  static const decelerate = Cubic(0.16, 1, 0.3, 1);

  /// Exits are quicker than entrances — nothing should be waited on to leave.
  static const accelerate = Cubic(0.4, 0, 1, 1);

  /// True when the OS asks for reduced motion.
  static bool isReduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  /// A duration honouring the OS setting: reduced motion collapses movement to
  /// an instant cut rather than a slow one, but callers keep opacity and
  /// colour changes so feedback is not lost.
  static Duration scale(BuildContext context, Duration duration) =>
      isReduced(context) ? Duration.zero : duration;
}

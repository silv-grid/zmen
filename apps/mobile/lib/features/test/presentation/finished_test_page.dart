import 'package:flutter/material.dart';

import '../../../core/services/app_services.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/test_flow_state.dart';
import '../domain/who_reference.dart';
import 'test_result_page.dart';

/// Matches `H_FinishedTestPage` / `FinishedLoadingPage`: the beat between the
/// last input and the report, during which the assessment is persisted.
class FinishedTestPage extends StatefulWidget {
  const FinishedTestPage({
    super.key,
    required this.flowState,
    required this.classificationResult,
  });

  final TestFlowState flowState;
  final String classificationResult;

  @override
  State<FinishedTestPage> createState() => _FinishedTestPageState();
}

class _FinishedTestPageState extends State<FinishedTestPage> {
  String? _error;
  bool _saving = true;

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Not initState: AppServices is an inherited widget. Saved once.
    if (_started) return;
    _started = true;
    _save();
  }

  Future<void> _save() async {
    // A retry starts clean: the old notice goes and the spinner returns.
    hideAppNotice(context);
    if (!_saving) setState(() => _saving = true);
    _error = null;
    final state = widget.flowState;
    final phLevel = state.phLevel ?? 0;
    final concentration = state.spermConcentration ?? 0;

    final metrics = WhoReference.buildMetrics(
      spermConcentration: concentration,
      phLevel: phLevel,
    );
    final abnormal = [
      for (final metric in metrics)
        if (!metric.isNormal) metric.parameter,
    ];

    try {
      await AppServices.of(context).assessmentRepository.save(
        classificationResult: widget.classificationResult,
        phLevel: phLevel,
        spermConcentration: concentration,
        viscosity: state.viscosity,
        abnormalCount: abnormal.length,
        abnormalParameters: abnormal,
      );
    } catch (e) {
      // A save failure must not cost the user their result: the report stays
      // reachable, and the notice offers a retry of the history write.
      if (mounted) {
        _error = 'Could not save to History: $e';
        showAppNotice(context, _error!, actionLabel: 'Retry', onAction: _save);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _openReport() {
    // The retry belongs to this page, so it goes with it. The report repeats
    // the failure (without a retry) if the save never landed.
    hideAppNotice(context);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => TestResultPage(
          flowState: widget.flowState,
          classificationResult: widget.classificationResult,
          saveError: _error,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const IconCircle(
                icon: Icons.check,
                tone: IconCircleTone.primary,
                size: 72,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Test complete',
                textAlign: TextAlign.center,
                style: AppTypography.heading,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                _saving
                    ? 'Saving your results…'
                    : 'Your ZMEN analysis report is ready.',
                textAlign: TextAlign.center,
                style: AppTypography.caption,
              ),
              const SizedBox(height: AppSpacing.xl),
              if (_saving)
                const CircularProgressIndicator()
              else
                PrimaryButton(label: 'View Results', onPressed: _openReport),
            ],
          ),
        ),
      ),
    );
  }
}

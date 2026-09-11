import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/repositories/pro_assessment_repository.dart';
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
  final _repo = ProAssessmentRepository();

  String? _error;
  bool _saving = true;

  @override
  void initState() {
    super.initState();
    _save();
  }

  Future<void> _save() async {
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
      await _repo.save(
        classificationResult: widget.classificationResult,
        phLevel: phLevel,
        spermConcentration: concentration,
        viscosity: state.viscosity ?? 0,
        abnormalCount: abnormal.length,
        abnormalParameters: abnormal,
      );
    } catch (e) {
      // A save failure must not cost the user their result — show the report
      // anyway and say the history write did not land.
      if (mounted) setState(() => _error = 'Could not save to History: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _openReport() => Navigator.of(context).pushReplacement(
    MaterialPageRoute(
      builder: (_) => TestResultPage(
        flowState: widget.flowState,
        classificationResult: widget.classificationResult,
        saveError: _error,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('🎉', style: TextStyle(fontSize: 72)),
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
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: AppTypography.caption.copyWith(
                    color: AppColors.dangerOnLight,
                  ),
                ),
              ],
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

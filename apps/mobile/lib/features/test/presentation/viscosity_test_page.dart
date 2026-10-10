import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/services/ai_client.dart';
import '../domain/test_flow_state.dart';
import 'finished_test_page.dart';
import 'phase_scaffold.dart';

/// Phase three — viscosity. Matches `F_ViscosityTestPage`, including the fact
/// that this phase is explicitly optional in the FlutterFlow flow: the user
/// can skip it and still get a classification, just a less accurate one.
class ViscosityTestPage extends StatefulWidget {
  const ViscosityTestPage({super.key, required this.flowState});

  final TestFlowState flowState;

  @override
  State<ViscosityTestPage> createState() => _ViscosityTestPageState();
}

class _ViscosityTestPageState extends State<ViscosityTestPage> {
  final _client = AiClient();

  double _viscosity = 45;
  bool _loading = false;
  String? _error;

  Future<void> _submit({required bool skipped}) async {
    final phLevel = widget.flowState.phLevel;
    final concentration = widget.flowState.spermConcentration;
    if (phLevel == null || concentration == null) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // The classifier always needs three features. When the user skips this
      // phase we still have to send something, so we send the midpoint and
      // record that it was not measured (see `skipped` on the result page).
      final viscosity = skipped ? 50.0 : _viscosity;

      final result = await _client.predict(
        spermConcentration: concentration,
        viscosity: viscosity,
        phLevel: phLevel,
      );
      final classification = result['classification_result']?.toString();

      if (classification == null) {
        setState(() {
          _error = 'The classifier did not return a result.';
          _loading = false;
        });
        return;
      }

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => FinishedTestPage(
            flowState: widget.flowState.copyWith(
              viscosity: skipped ? null : viscosity,
            ),
            classificationResult: classification,
          ),
        ),
      );
    } on AiClientException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PhaseScaffold(
      progress: 1,
      phaseLabel: 'Phase Three',
      title: 'Viscosity',
      heroPlaceholderIcon: Icons.opacity_outlined,
      notes: const [
        'The viscosity of semen, influenced by prostatic fluid, can change '
            'due to prostate diseases like BPH and prostatitis.',
        'This step is optional, however, proceeding would of course give a '
            'more accurate result, depending on the quality of the input you '
            'have given.',
      ],
      tutorialLabel: 'Watch the ZMEN Viscosity Test tutorial here',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Viscosity (${_viscosity.round()})',
            style: AppTypography.caption.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface,
            ),
          ),
          Slider(
            value: _viscosity,
            max: 100,
            activeColor: AppColors.primary,
            inactiveColor: AppColors.surfaceContainerHighest,
            onChanged: _loading
                ? null
                : (value) => setState(() => _viscosity = value),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              _error!,
              style: AppTypography.caption.copyWith(
                color: AppColors.error,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: 'Finish Test',
            loading: _loading,
            onPressed: () => _submit(skipped: false),
          ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            label: 'Skip This Step',
            variant: AppButtonVariant.ghost,
            onPressed: _loading ? null : () => _submit(skipped: true),
          ),
        ],
      ),
    );
  }
}

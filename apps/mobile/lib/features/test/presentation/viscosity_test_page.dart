import 'package:flutter/material.dart';

import '../../help/presentation/help_page.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/services/ai_client.dart';
import '../domain/test_flow_state.dart';
import 'finished_test_page.dart';
import 'capture_phase_layout.dart';

/// Phase three — viscosity. Matches `F_ViscosityTestPage`, including the fact
/// that this phase is explicitly optional in the FlutterFlow flow: the user
/// can skip it and still get a classification, just a less accurate one.
class ViscosityTestPage extends StatefulWidget {
  const ViscosityTestPage({super.key, required this.flowState, this.client});

  final TestFlowState flowState;

  /// Overrides the AI client in tests.
  final AiClient? client;

  @override
  State<ViscosityTestPage> createState() => _ViscosityTestPageState();
}

class _ViscosityTestPageState extends State<ViscosityTestPage> {
  late final AiClient _client = widget.client ?? AiClient();

  double _viscosity = 45;
  bool _loading = false;

  Future<void> _submit({required bool skipped}) async {
    final phLevel = widget.flowState.phLevel;
    final concentration = widget.flowState.spermConcentration;
    if (phLevel == null || concentration == null) return;

    hideAppNotice(context);
    setState(() => _loading = true);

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
        if (mounted) {
          showAppNotice(context, 'The classifier did not return a result.');
        }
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
      if (mounted) showAppNotice(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CapturePhaseLayout(
      progressDone: 3,
      title: 'Viscosity',
      body:
          'The viscosity of semen, influenced by prostatic fluid, can change '
          'due to prostate diseases like BPH and prostatitis.',
      icon: Icons.science_outlined,
      guideTitle: 'Viscosity',
      guideChildren: const [
        Text(
          'This step is optional, however, proceeding would of course give a '
          'more accurate result, depending on the quality of the input you '
          'have given.',
          style: AppTypography.body,
        ),
        SizedBox(height: AppSpacing.sm),
        HelpTopicLink(
          topic: HelpTopic.viscosity,
          label: 'Read the viscosity guide',
        ),
      ],
      viewport: _SliderViewport(
        value: _viscosity,
        enabled: !_loading,
        onChanged: (value) => setState(() => _viscosity = value),
      ),
      actions: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            boxShadow: captureGlowShadow,
          ),
          child: PrimaryButton(
            label: 'Finish Test',
            tone: PrimaryButtonTone.action,
            loading: _loading,
            onPressed: () => _submit(skipped: false),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TonalButton(
          label: 'Skip This Step',
          onPressed: _loading ? null : () => _submit(skipped: true),
        ),
      ],
    );
  }
}

/// Stands in for the camera viewport (decision D3: no viscosity model, so the
/// 0-100 slider stays). Same size and radius as [CameraViewport], light panel.
class _SliderViewport extends StatelessWidget {
  const _SliderViewport({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final double value;
  final bool enabled;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 7 / 8,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CameraViewport.radius),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.opacity_outlined,
                size: 48,
                color: AppColors.tertiary,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Viscosity (${value.round()})',
                style: AppTypography.caption.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.onSurface,
                ),
              ),
              Slider(
                value: value,
                max: 100,
                activeColor: AppColors.primary,
                inactiveColor: AppColors.surfaceContainerHighest,
                onChanged: enabled ? onChanged : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/services/ai_client.dart';
import '../domain/pro_flow_state.dart';
import 'pro_results_screen.dart';

/// Step 3 of PRO: manual viscosity entry (there is no image-derived
/// viscosity model — see `docs/ROADMAP.md` "Not planned"), then classify.
/// Ported from `ViscosityInputScreen.js`; motility is dropped because the
/// classifier never consumed it (docs/SCORING.md §3).
class ViscosityInputScreen extends StatefulWidget {
  const ViscosityInputScreen({super.key, required this.flowState});

  final ProFlowState flowState;

  @override
  State<ViscosityInputScreen> createState() => _ViscosityInputScreenState();
}

class _ViscosityInputScreenState extends State<ViscosityInputScreen> {
  final _client = AiClient();

  double _viscosity = 45;
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    final phLevel = widget.flowState.phLevel;
    final concentration = widget.flowState.spermConcentration;
    if (phLevel == null || concentration == null) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await _client.predict(
        spermConcentration: concentration,
        viscosity: _viscosity,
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
          builder: (_) => ProResultsScreen(
            classificationResult: classification,
            phLevel: phLevel,
            spermConcentration: concentration,
            viscosity: _viscosity,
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
    return Scaffold(
      appBar: AppBar(title: const Text('ZMEN PRO')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(
              title: 'Viscosity Input',
              subtitle: 'Manual factor for final PRO scoring',
            ),
            AppCard(
              elevated: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Viscosity (${_viscosity.round()})',
                    style: AppTypography.caption.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
                  Slider(
                    value: _viscosity,
                    min: 0,
                    max: 100,
                    activeColor: AppColors.primary,
                    inactiveColor: AppColors.muted,
                    onChanged: (value) => setState(() => _viscosity = value),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      _error!,
                      style: AppTypography.caption.copyWith(
                        color: AppColors.danger,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  PrimaryButton(
                    label: 'Generate PRO Results',
                    loading: _loading,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

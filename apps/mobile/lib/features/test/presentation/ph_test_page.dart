import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/services/ai_client.dart';
import '../../../data/services/image_source_policy.dart';
import '../domain/test_flow_state.dart';
import 'phase_scaffold.dart';
import 'semen_test_page.dart';

/// Phase one — pH testing. Matches `B_PhTestPage`.
class PhTestPage extends StatefulWidget {
  const PhTestPage({super.key});

  @override
  State<PhTestPage> createState() => _PhTestPageState();
}

class _PhTestPageState extends State<PhTestPage> {
  final _picker = ImagePicker();
  final _client = AiClient();

  XFile? _image;
  Uint8List? _imageBytes;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Wake a sleeping free-tier container while the user positions the strip.
    _client.ping();
  }

  Future<void> _capture() async {
    setState(() => _error = null);
    try {
      final picked = await _picker.pickImage(
        source: scanImageSource(),
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      setState(() {
        _image = picked;
        _imageBytes = bytes;
      });
    } catch (e) {
      setState(() => _error = 'Could not open the camera: $e');
    }
  }

  Future<void> _analyze() async {
    final image = _image;
    if (image == null) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await _client.detectPh(image);
      final phLevel = double.tryParse(result['ph_level']?.toString() ?? '');

      if (phLevel == null) {
        setState(() {
          _error =
              'Could not read a pH value from that image. Retake it with '
              'even lighting and the full strip visible.';
          _loading = false;
        });
        return;
      }

      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SemenTestPage(
            flowState: TestFlowState(phImage: image, phLevel: phLevel),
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
      progress: 1 / 3,
      phaseLabel: 'Phase One',
      title: 'pH Testing',
      heroBytes: _imageBytes,
      heroPlaceholderIcon: Icons.science_outlined,
      notes: const [
        'The prostate contributes alkaline fluid to semen, maintaining its '
            'pH. Changes in pH may reflect prostate infections or '
            'obstructions.',
        'pH levels can be measured using any of the following inputs: litmus '
            'paper, pH probe, or you can input manually if you already have '
            'results.',
      ],
      tutorialLabel: 'Watch the ZMEN pH Testing tutorial here',
      child: Column(
        children: [
          if (_error != null) ...[
            Text(
              _error!,
              style: AppTypography.caption.copyWith(
                color: AppColors.dangerOnLight,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          PrimaryButton(
            label: _image == null ? 'Capture Litmus Paper' : 'Retake Photo',
            variant: AppButtonVariant.secondary,
            onPressed: _loading ? null : _capture,
          ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            label: 'Continue',
            loading: _loading,
            onPressed: _image == null ? null : _analyze,
          ),
        ],
      ),
    );
  }
}

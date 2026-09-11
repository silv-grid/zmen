import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/services/ai_client.dart';
import '../../../data/services/image_source_policy.dart';
import '../domain/test_flow_state.dart';
import 'phase_scaffold.dart';
import 'viscosity_test_page.dart';

/// Phase two — semen image processing. Matches `D_SemenIpTestPage`.
class SemenTestPage extends StatefulWidget {
  const SemenTestPage({super.key, required this.flowState});

  final TestFlowState flowState;

  @override
  State<SemenTestPage> createState() => _SemenTestPageState();
}

class _SemenTestPageState extends State<SemenTestPage> {
  final _picker = ImagePicker();
  final _client = AiClient();

  XFile? _image;
  Uint8List? _imageBytes;
  bool _loading = false;
  String? _error;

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
      final result = await _client.spermCount(image);
      final concentration = (result['concentration'] as num?)?.toDouble();

      if (concentration == null) {
        setState(() {
          _error = 'Could not estimate a concentration from that image.';
          _loading = false;
        });
        return;
      }

      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ViscosityTestPage(
            flowState: widget.flowState.copyWith(
              semenImage: image,
              spermConcentration: concentration,
            ),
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
      progress: 2 / 3,
      phaseLabel: 'Phase Two',
      title: 'Semen Image Processing',
      heroBytes: _imageBytes,
      heroPlaceholderIcon: Icons.biotech_outlined,
      notes: const [
        'With the use of deep learning algorithms and image processing '
            'technology, monitoring sperm health with our phone is now '
            'possible, and can be enhanced with other attachments.',
        'Attach your USB Digital Microscope included with your ZMEN Kit. '
            'Other options are available as well.',
      ],
      tutorialLabel: 'Watch the ZMEN image processing tutorial here',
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
            label: _image == null ? 'Capture Sample Image' : 'Retake Photo',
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

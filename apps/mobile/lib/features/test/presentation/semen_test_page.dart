import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/theme.dart';
import '../../../data/services/ai_client.dart';
import '../../../data/services/image_source_policy.dart';
import '../domain/test_flow_state.dart';
import 'capture_phase_layout.dart';
import 'viscosity_test_page.dart';

/// Phase two: semen image processing. Matches `ui/test/Phase 2.png`.
class SemenTestPage extends StatefulWidget {
  const SemenTestPage({super.key, required this.flowState, this.client});

  final TestFlowState flowState;

  /// Overrides the AI client in tests.
  final AiClient? client;

  @override
  State<SemenTestPage> createState() => _SemenTestPageState();
}

class _SemenTestPageState extends State<SemenTestPage> {
  final _picker = ImagePicker();
  late final AiClient _client = widget.client ?? AiClient();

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
    return CapturePhaseLayout(
      progressDone: 2,
      title: 'Semen Image Processing',
      body:
          'With the use of deep learning algorithms and image processing '
          'technology, monitoring sperm health with our phone is now '
          'possible, and can be enhanced with other attachments.',
      icon: Icons.science_outlined,
      guideChildren: const [
        Text(
          'Attach your USB Digital Microscope included with your ZMEN Kit. '
          'Other options are available as well.',
          style: AppTypography.body,
        ),
        SizedBox(height: AppSpacing.sm),
        Text(
          'Watch the ZMEN image processing tutorial here',
          style: AppTypography.body,
        ),
      ],
      viewportContent: _imageBytes == null
          ? null
          : Image.memory(_imageBytes!, fit: BoxFit.cover),
      error: _error,
      hasImage: _image != null,
      loading: _loading,
      onCapture: _capture,
      onContinue: _analyze,
    );
  }
}

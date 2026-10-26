import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';

import '../../help/presentation/help_page.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/app_notice.dart';
import '../../../data/services/ai_client.dart';
import '../../../data/services/image_source_policy.dart';
import '../domain/test_flow_state.dart';
import 'camera_denied_panel.dart';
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
  bool _cameraDenied = false;
  bool _picking = false;

  Future<void> _capture({ImageSource? source}) async {
    hideAppNotice(context);
    setState(() {
      _cameraDenied = false;
      _picking = true;
    });
    try {
      final picked = await _picker.pickImage(
        source: source ?? scanImageSource(),
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _image = picked;
        _imageBytes = bytes;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      if (e.code == 'camera_access_denied') {
        // Continue must never send a photo that is no longer shown.
        setState(() {
          _image = null;
          _imageBytes = null;
          _cameraDenied = true;
        });
      } else {
        showAppNotice(context, 'Could not open the camera: $e');
      }
    } catch (e) {
      if (!mounted) return;
      showAppNotice(context, 'Could not open the camera: $e');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _analyze() async {
    final image = _image;
    if (image == null) return;

    hideAppNotice(context);
    setState(() => _loading = true);

    try {
      final result = await _client.spermCount(image);
      final concentration = (result['concentration'] as num?)?.toDouble();

      if (concentration == null) {
        if (mounted) {
          showAppNotice(
            context,
            'Could not estimate a concentration from that image.',
          );
        }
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
      if (mounted) showAppNotice(context, e.message);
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
        HelpTopicLink(
          topic: HelpTopic.samplePhoto,
          label: 'Read the sample photo guide',
        ),
      ],
      viewportContent: _viewportContent(),
      hasImage: _image != null,
      loading: _loading,
      onCapture: _capture,
      onGallery: () => _capture(source: ImageSource.gallery),
      picking: _picking,
      onContinue: _analyze,
    );
  }

  Widget? _viewportContent() {
    final data = _imageBytes;
    if (data != null) return Image.memory(data, fit: BoxFit.cover);
    if (_cameraDenied) {
      return CameraDeniedPanel(
        message:
            'Camera access is off. Allow it in your device settings, or '
            'tap Gallery below to choose a semen image.',
      );
    }
    return null;
  }
}

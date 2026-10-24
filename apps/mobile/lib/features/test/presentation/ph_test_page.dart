import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/app_notice.dart';
import '../../../data/services/ai_client.dart';
import '../../../data/services/image_source_policy.dart';
import '../domain/test_flow_state.dart';
import 'camera_denied_panel.dart';
import 'capture_phase_layout.dart';
import 'semen_test_page.dart';

/// Phase one: pH strip scan. Matches `ui/test/Phase 1.png`.
class PhTestPage extends StatefulWidget {
  const PhTestPage({super.key, this.client});

  /// Overrides the AI client in tests.
  final AiClient? client;

  @override
  State<PhTestPage> createState() => _PhTestPageState();
}

class _PhTestPageState extends State<PhTestPage> {
  final _picker = ImagePicker();
  late final AiClient _client = widget.client ?? AiClient();

  XFile? _image;
  Uint8List? _imageBytes;
  bool _loading = false;
  bool _cameraDenied = false;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    // Wake a sleeping free-tier container while the user positions the strip.
    _client.ping();
  }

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
      final result = await _client.detectPh(image);
      final phLevel = double.tryParse(result['ph_level']?.toString() ?? '');

      if (phLevel == null) {
        if (mounted) {
          showAppNotice(
            context,
            'Could not read a pH value from that image. Retake it with '
            'even lighting and the full strip visible.',
          );
        }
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
      if (mounted) showAppNotice(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CapturePhaseLayout(
      progressDone: 1,
      title: 'pH Strip Scan',
      body:
          'Dip the pH strip into the specimen for 1 second, tap off excess '
          'liquid, and place it directly onto the calibration card under '
          'bright, even lighting.',
      icon: Icons.science_outlined,
      guideChildren: const [
        Text(
          '1. Lay the calibration card flat in bright, even light.\n'
          '2. Place the wet strip inside the scan area on the card.\n'
          '3. Keep the whole card and strip inside the frame, with no '
          'glare or shadow.',
          style: AppTypography.body,
        ),
      ],
      viewportContent: _viewportContent(context),
      hasImage: _imageBytes != null,
      loading: _loading,
      onCapture: _capture,
      onGallery: () => _capture(source: ImageSource.gallery),
      picking: _picking,
      onContinue: _analyze,
    );
  }

  Widget? _viewportContent(BuildContext context) {
    final data = _imageBytes;
    if (data != null) {
      return Image.memory(data, fit: BoxFit.cover);
    }
    if (_cameraDenied) {
      return CameraDeniedPanel(
        message:
            'Camera access is off. Allow it in your device settings, or '
            'tap Gallery below to choose a photo of the strip.',
      );
    }
    return null;
  }
}

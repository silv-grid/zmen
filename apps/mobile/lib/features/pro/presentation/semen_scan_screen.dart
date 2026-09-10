import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/services/ai_client.dart';
import '../domain/pro_flow_state.dart';
import 'viscosity_input_screen.dart';

/// Step 2 of PRO: capture a semen microscopy photo, run the TFLite sperm
/// detector. Ported from `SemenScanScreen.js`.
class SemenScanScreen extends StatefulWidget {
  const SemenScanScreen({super.key, required this.flowState});

  final ProFlowState flowState;

  @override
  State<SemenScanScreen> createState() => _SemenScanScreenState();
}

class _SemenScanScreenState extends State<SemenScanScreen> {
  final _picker = ImagePicker();
  final _client = AiClient();

  File? _image;
  bool _loading = false;
  String? _error;

  Future<void> _capture() async {
    final picked = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked != null) {
      setState(() {
        _image = File(picked.path);
        _error = null;
      });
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
          _error = 'Could not estimate concentration from that image.';
          _loading = false;
        });
        return;
      }

      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ViscosityInputScreen(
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
              title: 'Semen Scan',
              subtitle: 'Image capture with AI concentration estimate',
            ),
            AppCard(
              elevated: true,
              child: Column(
                children: [
                  ScannerFrame(
                    label: 'Ready for sample image',
                    imagePath: _image?.path,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      _error!,
                      style: AppTypography.caption.copyWith(
                        color: AppColors.danger,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  PrimaryButton(
                    label: _image == null ? 'Capture Sample' : 'Retake',
                    variant: AppButtonVariant.secondary,
                    onPressed: _loading ? null : _capture,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  PrimaryButton(
                    label: 'Next: Viscosity Input',
                    loading: _loading,
                    onPressed: _image == null ? null : _analyze,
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

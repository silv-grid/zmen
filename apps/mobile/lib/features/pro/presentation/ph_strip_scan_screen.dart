import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/services/ai_client.dart';
import '../domain/pro_flow_state.dart';
import 'semen_scan_screen.dart';

/// Step 1 of PRO: capture a pH strip photo and send it to the AI server.
/// Ported from `PhStripScanScreen.js`; the capture is real, not mocked.
class PhStripScanScreen extends StatefulWidget {
  const PhStripScanScreen({super.key});

  @override
  State<PhStripScanScreen> createState() => _PhStripScanScreenState();
}

class _PhStripScanScreenState extends State<PhStripScanScreen> {
  final _picker = ImagePicker();
  final _client = AiClient();

  File? _image;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Wake a sleeping free-tier container while the user positions the strip.
    _client.ping();
  }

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
      final result = await _client.detectPh(image);
      final phLevel = double.tryParse(result['ph_level']?.toString() ?? '');

      if (phLevel == null) {
        setState(() {
          _error =
              'Could not read a pH value from that image. Retake with '
              'even lighting and the full strip visible.';
          _loading = false;
        });
        return;
      }

      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SemenScanScreen(
            flowState: ProFlowState(phImage: image, phLevel: phLevel),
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
              title: 'pH Strip Scan',
              subtitle: 'First step in PRO analysis',
            ),
            AppCard(
              elevated: true,
              child: Column(
                children: [
                  ScannerFrame(
                    label: 'Place pH strip in center area',
                    imagePath: _image?.path,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.radiusMd,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tips',
                          style: AppTypography.caption.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.text,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          'Avoid glare, keep camera 10-15 cm away, and wait '
                          'for stable focus before capture.',
                          style: AppTypography.caption,
                        ),
                      ],
                    ),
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
                    label: _image == null ? 'Capture Strip' : 'Retake',
                    variant: AppButtonVariant.secondary,
                    onPressed: _loading ? null : _capture,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  PrimaryButton(
                    label: 'Continue To Semen Scan',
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

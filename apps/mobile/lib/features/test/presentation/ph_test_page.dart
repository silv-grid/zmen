import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/services/ai_client.dart';
import '../../../data/services/image_source_policy.dart';
import '../domain/test_flow_state.dart';
import 'semen_test_page.dart';

const _instructionRadius = 4.0;

/// Soft teal glow under Capture, as in the PNG.
final _captureShadow = <BoxShadow>[
  BoxShadow(
    color: AppColors.primary.withValues(alpha: 0.25),
    offset: const Offset(0, 4),
    blurRadius: 12,
  ),
];

/// Short, quiet help pill: 40 dp, 13 pt medium grey label and icon.
class _GuideHelpButton extends StatelessWidget {
  const _GuideHelpButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final grey = scheme.onSurfaceVariant;

    return SizedBox(
      height: 40,
      child: TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: scheme.secondaryContainer,
          foregroundColor: grey,
          shape: const StadiumBorder(),
          textStyle: AppTypography.button.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        icon: Icon(Icons.help_outline, size: 16, color: grey),
        label: const Text('Card Guide Help'),
      ),
    );
  }
}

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
  String? _error;
  bool _cameraDenied = false;

  @override
  void initState() {
    super.initState();
    // Wake a sleeping free-tier container while the user positions the strip.
    _client.ping();
  }

  Future<void> _capture({ImageSource? source}) async {
    setState(() {
      _error = null;
      _cameraDenied = false;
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
      setState(() {
        if (e.code == 'camera_access_denied') {
          _cameraDenied = true;
        } else {
          _error = 'Could not open the camera: $e';
        }
      });
    } catch (e) {
      if (!mounted) return;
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
    final scheme = Theme.of(context).colorScheme;
    final hasImage = _imageBytes != null;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppTopBar(
        title: '',
        leading: TopBarLeading.close,
        onLeading: () => confirmExitTest(context),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageGutter,
            AppSpacing.xs,
            AppSpacing.pageGutter,
            AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PhaseProgress(done: 1),
              const SizedBox(height: AppSpacing.md),
              // The PNG card is flat white with near-square corners, unlike
              // AppCard's radius 24.
              DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(_instructionRadius),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.cardPadding),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const IconCircle(
                        icon: Icons.science_outlined,
                        tone: IconCircleTone.primary,
                        size: 40,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'pH Strip Scan',
                              style: AppTypography.titleSmall,
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              'Dip the pH strip into the specimen for 1 '
                              'second, tap off excess liquid, and place it '
                              'directly onto the calibration card under '
                              'bright, even lighting.',
                              style: AppTypography.body.copyWith(
                                fontSize: 14,
                                height: 1.4,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              CameraViewport(
                showGuide: false,
                child: _viewportContent(context),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _error!,
                  style: AppTypography.caption.copyWith(color: AppColors.error),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              if (hasImage)
                PrimaryButton(
                  label: 'Continue',
                  tone: PrimaryButtonTone.action,
                  loading: _loading,
                  onPressed: _analyze,
                )
              else
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: _captureShadow,
                  ),
                  child: PrimaryButton(
                    label: 'Capture',
                    icon: Icons.photo_camera,
                    tone: PrimaryButtonTone.action,
                    onPressed: _capture,
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              if (hasImage)
                TonalButton(
                  label: 'Retake Photo',
                  icon: Icons.refresh,
                  onPressed: _loading ? null : _capture,
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: _GuideHelpButton(
                    onPressed: () => _showCardGuide(context),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _viewportContent(BuildContext context) {
    final data = _imageBytes;
    if (data != null) {
      return Image.memory(data, fit: BoxFit.cover);
    }
    if (_cameraDenied) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.no_photography_outlined,
              size: 40,
              color: Colors.white70,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Camera access is off. Allow it in your device settings, or '
              'choose a photo of the strip from your gallery.',
              textAlign: TextAlign.center,
              style: AppTypography.body.copyWith(color: Colors.white),
            ),
            const SizedBox(height: AppSpacing.md),
            PrimaryButton(
              label: 'Choose from gallery',
              icon: Icons.photo_library_outlined,
              tone: PrimaryButtonTone.action,
              expand: false,
              onPressed: () => _capture(source: ImageSource.gallery),
            ),
          ],
        ),
      );
    }
    return null;
  }

  void _showCardGuide(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceContainerLowest,
      showDragHandle: true,
      builder: (_) => const Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.pageGutter,
          0,
          AppSpacing.pageGutter,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Card Guide', style: AppTypography.headingMedium),
            SizedBox(height: AppSpacing.sm),
            Text(
              '1. Lay the calibration card flat in bright, even light.\n'
              '2. Place the wet strip inside the scan area on the card.\n'
              '3. Keep the whole card and strip inside the frame, with no '
              'glare or shadow.',
              style: AppTypography.body,
            ),
          ],
        ),
      ),
    );
  }
}

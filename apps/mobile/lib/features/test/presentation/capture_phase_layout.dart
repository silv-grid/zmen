import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';

const _instructionRadius = 4.0;

/// Soft teal glow under the primary action (Capture, Finish Test), as in the
/// PNG.
final captureGlowShadow = <BoxShadow>[
  BoxShadow(
    color: AppColors.primary.withValues(alpha: 0.15),
    offset: const Offset(0, 4),
    blurRadius: 20,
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

/// Shared layout of the capture phases (`ui/test/Phase 1.png` and
/// `Phase 2.png`): close bar, progress, instruction card, camera viewport,
/// Capture, Card Guide Help. The pages own their state and callbacks.
class CapturePhaseLayout extends StatelessWidget {
  const CapturePhaseLayout({
    super.key,
    required this.progressDone,
    required this.title,
    required this.body,
    required this.icon,
    required this.guideChildren,
    this.hasImage = false,
    this.loading = false,
    this.onCapture,
    this.onContinue,
    this.onGallery,
    this.picking = false,
    this.viewport,
    this.actions,
    this.viewportContent,
    this.error,
    this.guideTitle = 'Card Guide',
  });

  /// Completed progress segments (1 for pH, 2 for semen).
  final int progressDone;
  final String title;
  final String body;
  final IconData icon;

  /// Content of the Card Guide Help bottom sheet.
  final List<Widget> guideChildren;
  final String guideTitle;

  /// Shown inside the viewport: the photo, or the camera-denied panel.
  final Widget? viewportContent;
  final String? error;
  final bool hasImage;
  final bool loading;
  final VoidCallback? onCapture;
  final VoidCallback? onContinue;

  /// Gallery pick, always shown beside Capture, or beside Retake Photo once a
  /// photo is chosen (ELE-96, ELE-99; the PNG has Capture alone).
  final VoidCallback? onGallery;

  /// A picker is open: Capture, Retake and Gallery are inert until it returns.
  final bool picking;

  /// Replaces the camera viewport (Phase 3 holds the viscosity slider).
  final Widget? viewport;

  /// Replaces the Capture / Continue block; the help pill still follows.
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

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
              PhaseProgress(done: progressDone),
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
                      IconCircle(
                        icon: icon,
                        tone: IconCircleTone.primary,
                        size: 40,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: AppTypography.titleSmall),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              body,
                              style: AppTypography.body.copyWith(
                                fontSize: 14,
                                height: 1.6,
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
              viewport ??
                  CameraViewport(showGuide: false, child: viewportContent),
              if (error != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  error!,
                  style: AppTypography.caption.copyWith(color: AppColors.error),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              if (actions != null) ...[
                ...actions!,
                const SizedBox(height: AppSpacing.sm),
                _helpPill(context),
              ] else ...[
                if (hasImage) ...[
                  PrimaryButton(
                    label: 'Continue',
                    tone: PrimaryButtonTone.action,
                    loading: loading,
                    onPressed: onContinue,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _withGallery(
                    context,
                    TonalButton(
                      label: 'Retake Photo',
                      icon: Icons.refresh,
                      onPressed: picking || loading ? null : onCapture,
                    ),
                  ),
                ] else ...[
                  _withGallery(
                    context,
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: captureGlowShadow,
                      ),
                      child: PrimaryButton(
                        label: 'Capture',
                        icon: Icons.photo_camera,
                        tone: PrimaryButtonTone.action,
                        onPressed: picking ? null : onCapture,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _helpPill(context),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// [first] (Capture or Retake Photo) with the Gallery pill beside it.
  Widget _withGallery(BuildContext context, Widget first) {
    if (onGallery == null) return first;

    final inert = picking || loading;
    final gallery = Semantics(
      button: true,
      enabled: !inert,
      label: 'Choose from gallery',
      onTap: inert ? null : onGallery,
      excludeSemantics: true,
      child: PrimaryButton.outlined(
        label: 'Gallery',
        icon: Icons.photo_library_outlined,
        expand: _stackActions(context),
        onPressed: inert ? null : onGallery,
      ),
    );

    // Large text: both full width, one above the other, so neither label is
    // squeezed.
    if (_stackActions(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          first,
          const SizedBox(height: AppSpacing.xs),
          gallery,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        const SizedBox(width: AppSpacing.xs),
        gallery,
      ],
    );
  }

  bool _stackActions(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) > 1.3;

  Widget _helpPill(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: _GuideHelpButton(onPressed: () => _showGuide(context)),
  );

  void _showGuide(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceContainerLowest,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.pageGutter,
          0,
          AppSpacing.pageGutter,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(guideTitle, style: AppTypography.headingMedium),
            const SizedBox(height: AppSpacing.sm),
            ...guideChildren,
          ],
        ),
      ),
    );
  }
}

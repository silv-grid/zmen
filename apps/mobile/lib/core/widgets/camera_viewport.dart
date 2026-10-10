import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Rounded, dark frame for the camera preview in the test phases: optional
/// flash toggle top-left and an overlay guide. It does not touch the camera
/// plugin; pass the preview as [child].
class CameraViewport extends StatelessWidget {
  const CameraViewport({
    super.key,
    this.child,
    this.flashOn = false,
    this.onFlashToggle,
    this.showGuide = true,
    this.aspectRatio = 7 / 8,
  });

  /// The live preview. When null a camera placeholder is drawn.
  final Widget? child;
  final bool flashOn;

  /// Shows the flash toggle when set.
  final VoidCallback? onFlashToggle;
  final bool showGuide;
  final double aspectRatio;

  static const radius = 20.0;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: ColoredBox(
          key: const ValueKey('camera-viewport-backdrop'),
          color: Theme.of(context).colorScheme.onSurface,
          child: Stack(
            fit: StackFit.expand,
            children: [
              child ??
                  const Center(
                    child: Icon(
                      Icons.photo_camera_outlined,
                      size: 40,
                      color: Colors.white54,
                    ),
                  ),
              if (showGuide)
                IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: DecoratedBox(
                      key: const ValueKey('camera-guide'),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white54, width: 1.5),
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusSm,
                        ),
                      ),
                    ),
                  ),
                ),
              if (onFlashToggle != null)
                Positioned(
                  top: AppSpacing.xxs,
                  left: AppSpacing.xxs,
                  child: Tooltip(
                    message: 'Flash',
                    child: InkWell(
                      onTap: onFlashToggle,
                      customBorder: const CircleBorder(),
                      child: SizedBox.square(
                        dimension: 48,
                        child: Center(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.4),
                              shape: BoxShape.circle,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.xs),
                              child: Icon(
                                flashOn ? Icons.flash_on : Icons.flash_off,
                                size: 20,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

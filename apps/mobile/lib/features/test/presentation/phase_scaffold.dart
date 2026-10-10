import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';

/// Shared layout for the three test phases. Each phase is the same shape —
/// progress header, hero illustration, an explanatory note with a tutorial
/// link, then the phase-specific input — so it lives here once rather than
/// being repeated three times.
class PhaseScaffold extends StatelessWidget {
  const PhaseScaffold({
    super.key,
    required this.progress,
    required this.phaseLabel,
    required this.title,
    required this.notes,
    required this.tutorialLabel,
    required this.child,
    this.heroBytes,
    this.heroPlaceholderIcon = Icons.science_outlined,
  });

  final double progress;
  final String phaseLabel;
  final String title;
  final List<String> notes;
  final String tutorialLabel;

  /// Phase-specific controls (capture buttons, sliders, errors).
  final Widget child;

  /// Captured photo preview, when the phase has one.
  final Uint8List? heroBytes;
  final IconData heroPlaceholderIcon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PhaseHeader(
                progress: progress,
                phaseLabel: phaseLabel,
                title: title,
              ),
              const SizedBox(height: AppSpacing.lg),
              _Hero(bytes: heroBytes, placeholderIcon: heroPlaceholderIcon),
              const SizedBox(height: AppSpacing.lg),
              NoteCard(
                paragraphs: notes,
                linkLabel: tutorialLabel,
                onLinkTap: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Tutorial videos are not wired up yet.'),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.bytes, required this.placeholderIcon});

  final Uint8List? bytes;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final data = bytes;

    return Center(
      child: Container(
        width: 220,
        height: 220,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          border: Border.all(color: AppColors.surfaceContainerHighest),
        ),
        // The photo replacing the placeholder is the only confirmation the
        // capture worked, so it is worth making legible as a change.
        child: AnimatedSwitcher(
          duration: AppMotion.scale(context, AppMotion.state),
          switchInCurve: AppMotion.decelerate,
          switchOutCurve: AppMotion.accelerate,
          child: data == null
              ? Icon(
                  placeholderIcon,
                  key: const ValueKey('placeholder'),
                  size: 64,
                  color: AppColors.surfaceContainerHighest,
                )
              : Image.memory(
                  data,
                  key: ValueKey(data.lengthInBytes),
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';

/// Matches `HelpPage`: a featured video card above the tutorial list. The
/// FlutterFlow project backs these with `Vid1_Page`–`Vid6_Page`; here they are
/// listed but not yet playable, since no video assets ship with this repo.
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  static const _tutorials = [
    'ZMEN pH Testing',
    'ZMEN Semen Image Processing',
    'ZMEN Viscosity Test',
    'Using your ZMEN Testing Kit',
    'Reading your ZMEN Analysis Report',
    'Improving your input quality',
  ];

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
              const PageBackButton(),
              const SizedBox(height: AppSpacing.sm),
              Text('Help & Guides', style: AppTypography.subheading),
              const SizedBox(height: AppSpacing.lg),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  border: Border.all(color: AppColors.surfaceContainerHighest),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 140,
                      width: double.infinity,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusMd,
                        ),
                      ),
                      child: const Icon(
                        Icons.play_circle_outline,
                        size: 48,
                        color: AppColors.surfaceContainerHighest,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'FEATURED VIDEO',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.secondary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      'ZMEN App: Introduction',
                      style: AppTypography.subheading,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SizedBox(
                      width: 160,
                      child: PrimaryButton(
                        label: 'Watch Now',
                        onPressed: () => _notAvailable(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text('Video Tutorials', style: AppTypography.subheading),
              const SizedBox(height: AppSpacing.sm),
              for (final tutorial in _tutorials)
                InkWell(
                  onTap: () => _notAvailable(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.md,
                    ),
                    decoration: const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: AppColors.surfaceContainerHighest,
                          width: 0.5,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.play_circle_outline,
                          color: AppColors.secondary,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(tutorial, style: AppTypography.body),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          color: AppColors.surfaceContainerHighest,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _notAvailable(BuildContext context) =>
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tutorial videos are not bundled with this build yet.'),
        ),
      );
}

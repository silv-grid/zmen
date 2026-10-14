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
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: const AppTopBar(title: 'Help & Guides'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageGutter,
            AppSpacing.xl,
            AppSpacing.pageGutter,
            AppSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 140,
                      width: double.infinity,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusInner,
                        ),
                      ),
                      child: const IconCircle(
                        icon: Icons.play_arrow,
                        tone: IconCircleTone.soft,
                        size: 56,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'FEATURED VIDEO',
                      style: AppTypography.overline.copyWith(
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      'ZMEN App: Introduction',
                      style: AppTypography.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    PrimaryButton(
                      label: 'Watch Now',
                      icon: Icons.play_arrow,
                      expand: false,
                      onPressed: () => _notAvailable(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              const SectionHeader(label: 'Video Tutorials'),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < _tutorials.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          indent: AppSpacing.md,
                          endIndent: AppSpacing.md,
                          color: scheme.surfaceContainer,
                        ),
                      SettingsRow(
                        icon: Icons.play_circle_outline,
                        title: _tutorials[i],
                        tone: IconCircleTone.secondary,
                        onTap: () => _notAvailable(context),
                      ),
                    ],
                  ],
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

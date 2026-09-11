import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import 'ph_test_page.dart';

/// Matches `A_StartTestPage`: four reminder cards in a 2x2 grid, then the
/// not-a-diagnosis caution before the flow begins.
class StartTestPage extends StatelessWidget {
  const StartTestPage({super.key});

  static const _reminders = [
    'We advise that you be in the comfort of your own home, in a '
        'non-distracting environment',
    'Have your samples ready and at the right conditions',
    'Make sure you have your Testing Kit at your disposal, as well as other '
        'medical records (if any)',
    'Your phone should be charged at least 80% full, and is connected to the '
        'internet',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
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
              IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back, color: AppColors.primary),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              const SizedBox(height: AppSpacing.md),
              Center(
                child: Text(
                  'Important reminders\nbefore we start the test...',
                  textAlign: TextAlign.center,
                  style: AppTypography.heading,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: AppSpacing.md,
                crossAxisSpacing: AppSpacing.md,
                childAspectRatio: 0.95,
                children: [
                  for (final reminder in _reminders)
                    _ReminderCard(text: reminder),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              const NoteCard(
                kind: NoteKind.caution,
                paragraphs: [
                  'The ZMEN Mobile App and Testing Kit are simply tools that '
                      'can help you make informed decisions for your prostate '
                      'health, and results should not be treated as '
                      'professional diagnosis. We recommend checking with a '
                      'doctor near you for professional help.',
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              PrimaryButton(
                label: 'I Understand, Begin Test',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PhTestPage()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.muted),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppTypography.caption.copyWith(color: AppColors.text),
      ),
    );
  }
}

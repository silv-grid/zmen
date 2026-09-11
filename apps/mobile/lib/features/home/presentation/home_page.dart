import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/history_entry.dart';
import '../../../data/repositories/pro_assessment_repository.dart';
import '../../doctor/presentation/call_doctor_page.dart';
import '../../history/presentation/history_page.dart';
import '../../profile/presentation/account_settings_page.dart';
import '../../test/presentation/start_test_page.dart';

/// Matches `HomePage`: ZMEN wordmark with an account avatar, a greeting, the
/// primary "Start a Test Now" card, then a Previous Tests preview.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final name = FirebaseAuth.instance.currentUser?.displayName;
    final repo = ProAssessmentRepository();

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ZmenLogo(fontSize: 22),
                  GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AccountSettingsPage(),
                      ),
                    ),
                    child: const CircleAvatar(
                      radius: 20,
                      backgroundColor: Color(0xFFE4E4EC),
                      child: Icon(Icons.person, color: Color(0xFF6E6E7A)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                name == null || name.isEmpty
                    ? 'Good Day, User!'
                    : 'Good Day, $name!',
                style: AppTypography.display.copyWith(fontSize: 28),
              ),
              const SizedBox(height: AppSpacing.lg),
              _StartTestCard(),
              const SizedBox(height: AppSpacing.xl),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Previous Tests', style: AppTypography.subheading),
                  GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const HistoryPage()),
                    ),
                    child: Text(
                      'View More',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.secondary,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              StreamBuilder<List<HistoryEntry>>(
                stream: repo.watchHistory(limit: 4),
                builder: (context, snapshot) {
                  final entries = snapshot.data ?? const <HistoryEntry>[];

                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(AppSpacing.lg),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  if (entries.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.lg,
                      ),
                      child: Text(
                        'No tests yet. Your results will appear here once you '
                        'complete a ZMEN test.',
                        style: AppTypography.caption,
                      ),
                    );
                  }

                  return Column(
                    children: [
                      for (final entry in entries)
                        PreviousTestTile(
                          date: _formatDate(entry.createdAt),
                          diagnosis: entry.result,
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSpacing.xl),
              PrimaryButton(
                label: 'Call a Doctor',
                variant: AppButtonVariant.ghost,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CallDoctorPage()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatDate(DateTime? date) {
    if (date == null) return 'Just now';
    return '${date.month}/${date.day}/${date.year}';
  }
}

class _StartTestCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xl,
      ),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.muted),
      ),
      child: Column(
        children: [
          const Text('👋', style: TextStyle(fontSize: 64)),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Be there for your wife and kids.\n'
            'Ease uncertainty with a test today.',
            textAlign: TextAlign.center,
            style: AppTypography.caption.copyWith(color: AppColors.text),
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Start a Test Now',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const StartTestPage()),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            label: 'Buy your Testing Kit',
            variant: AppButtonVariant.ghost,
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Testing kit ordering is not wired up yet.'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

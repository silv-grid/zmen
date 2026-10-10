import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/history_entry.dart';
import '../../../data/models/risk_level.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/pro_assessment_repository.dart';
import '../../doctor/presentation/call_doctor_page.dart';
import '../../history/presentation/history_detail_page.dart';
import '../../history/presentation/history_page.dart';
import '../../profile/presentation/account_settings_page.dart';
import '../../test/presentation/start_test_page.dart';

/// Matches `HomePage`: ZMEN wordmark with an account avatar, a greeting, the
/// primary "Start a Test Now" card, then a Previous Tests preview.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  /// See `HistoryPage`: subscribed once, not rebuilt into a new stream.
  late final Stream<List<HistoryEntry>> _recent = ProAssessmentRepository()
      .watchHistory(limit: 4);

  @override
  Widget build(BuildContext context) {
    final name = AuthRepository().currentUser?.displayName;

    return Scaffold(
      backgroundColor: AppColors.surface,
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
                    child: CircleAvatar(
                      radius: 20,
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.surfaceContainer,
                      child: Icon(
                        Icons.person,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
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
                  // Flexible so a large text scale wraps rather than pushing
                  // "View More" off the edge.
                  Flexible(
                    child: Text(
                      'Previous Tests',
                      style: AppTypography.subheading,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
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
                stream: _recent,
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
                          risk: RiskLevel.fromBadge(entry.resultBadge),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => HistoryDetailPage(entry: entry),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              // A listed diagnosis is still a result, so it carries the same
              // disclaimer the full report does.
              Text(
                'Screening support only. Not a diagnosis.',
                style: AppTypography.caption,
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
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.surfaceContainerHighest),
      ),
      child: Column(
        children: [
          Text('👋', style: AppTypography.emoji(64)),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Be there for your wife and kids.\n'
            'Ease uncertainty with a test today.',
            textAlign: TextAlign.center,
            style: AppTypography.caption.copyWith(color: AppColors.onSurface),
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Start a Test Now',
            // rootNavigator: the flow must sit above the shell, not inside
            // the Home tab. Pushed into the tab it keeps the navigation bar
            // visible, and tapping Home mid-scan pops the whole test without
            // the exit confirmation PhaseHeader exists to enforce.
            onPressed: () => Navigator.of(
              context,
              rootNavigator: true,
            ).push(MaterialPageRoute(builder: (_) => const StartTestPage())),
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

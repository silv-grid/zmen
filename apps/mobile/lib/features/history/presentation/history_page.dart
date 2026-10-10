import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/history_entry.dart';
import '../../../data/models/risk_level.dart';
import '../../../data/repositories/pro_assessment_repository.dart';
import 'history_detail_page.dart';

/// Matches `HistoryPage`: "Previous Tests", then results grouped by where they
/// came from — the app itself versus the ZMEN device kit.
///
/// Only the app group is populated today; nothing in this codebase writes
/// device-kit results, so that section renders its empty state rather than
/// being hidden, to keep the structure honest about what exists.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  /// Subscribed once. Building the stream inside `build` would resubscribe on
  /// every rebuild, resetting the StreamBuilder to its waiting state and
  /// leaving the spinner up forever.
  late final Stream<List<HistoryEntry>> _history = ProAssessmentRepository()
      .watchHistory();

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
              Text('Previous Tests', style: AppTypography.subheading),
              const SizedBox(height: AppSpacing.lg),
              Center(
                child: Text(
                  'Zmen Mobile App Results',
                  style: AppTypography.heading.copyWith(fontSize: 22),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              StreamBuilder<List<HistoryEntry>>(
                stream: _history,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(AppSpacing.lg),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  if (snapshot.hasError) {
                    return Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Text(
                        'Could not load history: ${snapshot.error}',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.dangerOnLight,
                        ),
                      ),
                    );
                  }

                  final entries = snapshot.data ?? const <HistoryEntry>[];
                  if (entries.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.lg,
                      ),
                      child: Text(
                        'No tests yet. Results appear here once you complete '
                        'a ZMEN test.',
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
              Center(
                child: Text(
                  'Zmen Device Kit Results',
                  style: AppTypography.heading.copyWith(fontSize: 22),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: Text(
                  'No device kit results. The ZMEN hardware kit does not sync '
                  'with this app yet.',
                  style: AppTypography.caption,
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

import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/history_entry.dart';
import '../../../data/repositories/pro_assessment_repository.dart';

/// Matches `HistoryPage`: "Previous Tests", then results grouped by where they
/// came from — the app itself versus the ZMEN device kit.
///
/// Only the app group is populated today; nothing in this codebase writes
/// device-kit results, so that section renders its empty state rather than
/// being hidden, to keep the structure honest about what exists.
class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = ProAssessmentRepository();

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
                stream: repo.watchHistory(),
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
                          color: AppColors.danger,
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
                        ),
                    ],
                  );
                },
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

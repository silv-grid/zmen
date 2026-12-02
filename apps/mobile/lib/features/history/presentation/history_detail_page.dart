import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../core/services/app_services.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/history_entry.dart';
import '../../test/domain/test_flow_state.dart';
import '../../test/presentation/test_result_page.dart';

/// Matches `History_TestResult_Page`: a past result reopened as its full ZMEN
/// Analysis Report.
///
/// A history entry only carries a summary. The measured values live in the
/// `pro_assessments` document it points at through `sourceId`, which is
/// fetched here and rendered through the same report page a fresh test ends
/// on, so the two can never drift apart.
class HistoryDetailPage extends StatefulWidget {
  const HistoryDetailPage({super.key, required this.entry});

  final HistoryEntry entry;

  @override
  State<HistoryDetailPage> createState() => _HistoryDetailPageState();
}

class _HistoryDetailPageState extends State<HistoryDetailPage> {
  /// Fetched once, not in `build`, so a rebuild does not refetch.
  Future<Map<String, dynamic>?>? _assessment;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _assessment ??= AppServices.of(
      context,
    ).assessmentRepository.getAssessment(widget.entry.sourceId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _assessment,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: AppColors.surface,
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return _Message(
            'Could not load this result: ${snapshot.error}',
            isError: true,
          );
        }

        final data = snapshot.data;
        if (data == null) {
          return const _Message(
            'This result could not be found. It may have been saved before '
            'your account was connected.',
          );
        }

        return TestResultPage(
          flowState: TestFlowState.fromAssessment(data),
          classificationResult:
              data['classificationResult'] as String? ?? widget.entry.result,
          date:
              (data['createdAt'] as Timestamp?)?.toDate() ??
              widget.entry.createdAt,
          closeLabel: 'Back to History',
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.isError = false});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PageBackButton(),
              const SizedBox(height: AppSpacing.xl),
              Text(
                text,
                style: AppTypography.body.copyWith(
                  color: isError ? AppColors.error : AppColors.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

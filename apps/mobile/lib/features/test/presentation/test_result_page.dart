import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/risk_level.dart';
import '../../doctor/presentation/call_doctor_page.dart';
import '../domain/test_flow_state.dart';
import '../domain/who_reference.dart';

/// Matches `I_TestResultPage`: the ZMEN Analysis Report — date, verdict glyph,
/// a note on input quality, the measured values, and the possible diagnosis.
class TestResultPage extends StatelessWidget {
  const TestResultPage({
    super.key,
    required this.flowState,
    required this.classificationResult,
    this.saveError,
    this.date,
    this.closeLabel = 'Back to Home',
  });

  final TestFlowState flowState;
  final String classificationResult;
  final String? saveError;

  /// When the test was taken. Null means just now; History passes the stored
  /// timestamp so a reopened report does not show today's date.
  final DateTime? date;

  final String closeLabel;

  RiskLevel get _risk => RiskLevel.fromClassification(classificationResult);

  @override
  Widget build(BuildContext context) {
    final phLevel = flowState.phLevel;
    final concentration = flowState.spermConcentration;
    final viscosity = flowState.viscosity;

    final metrics = WhoReference.buildMetrics(
      spermConcentration: concentration ?? 0,
      phLevel: phLevel ?? 0,
    );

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
              Align(
                alignment: Alignment.centerRight,
                child: HeaderIconButton(
                  icon: Icons.close,
                  tooltip: 'Done',
                  onPressed: () =>
                      Navigator.of(context).popUntil((r) => r.isFirst),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Center(
                child: Column(
                  children: [
                    Text(
                      _formatDate(date ?? DateTime.now()),
                      style: AppTypography.caption.copyWith(
                        color: AppColors.secondaryOnLight,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text('ZMEN Analysis Report', style: AppTypography.heading),
                    const SizedBox(height: AppSpacing.lg),
                    _Arrival(
                      child: Text(
                        _risk == RiskLevel.low ? '✅' : '⚠️',
                        style: AppTypography.emoji(56),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Below are the results of the ZMEN test analysis. Please '
                      'note that the accuracy of the results also relies on '
                      'the quality of the input.',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Click here to access video tutorials and guides on how '
                      'to improve your inputs.',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.primary,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _ResultRow(
                      label: 'Sperm Count',
                      value: concentration == null
                          ? 'n/a'
                          : '${concentration.toStringAsFixed(0)} M/mL',
                    ),
                    _ResultRow(
                      label: 'Sperm Viscosity',
                      value: viscosity == null
                          ? 'n/a'
                          : viscosity.toStringAsFixed(0),
                    ),
                    _ResultRow(
                      label: 'pH Level',
                      value: phLevel == null
                          ? 'n/a'
                          : phLevel.toStringAsFixed(1),
                    ),
                    // Not measured by any part of the pipeline — the AI server
                    // has no model for these (docs/SCORING.md §5).
                    const _ResultRow(label: 'Sperm Volume', value: 'n/a'),
                    const _ResultRow(label: 'Sperm Motility', value: 'n/a'),
                    const SizedBox(height: AppSpacing.lg),
                    Center(
                      child: _Arrival(
                        // Just behind the glyph, so the verdict reads as one
                        // arrival rather than two things appearing at once.
                        delay: const Duration(milliseconds: 90),
                        child: Column(
                          children: [
                            Text(
                              'Possible Diagnosis:',
                              style: AppTypography.subheading,
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              classificationResult,
                              style: AppTypography.body.copyWith(
                                fontWeight: FontWeight.w700,
                                color: _risk.color,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Measured against WHO 2021', style: AppTypography.caption),
              const SizedBox(height: AppSpacing.sm),
              for (final metric in metrics)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '${metric.parameter}  (${metric.reference})',
                          style: AppTypography.caption,
                        ),
                      ),
                      Text(
                        metric.status,
                        style: AppTypography.caption.copyWith(
                          fontWeight: FontWeight.w700,
                          color: metric.isNormal
                              ? AppColors.successOnLight
                              : AppColors.dangerOnLight,
                        ),
                      ),
                    ],
                  ),
                ),
              if (saveError != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  saveError!,
                  style: AppTypography.caption.copyWith(
                    color: AppColors.dangerOnLight,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              const NoteCard(
                kind: NoteKind.caution,
                paragraphs: [
                  'Screening support only. Not a diagnosis. We strongly '
                      'recommend consulting your results with a doctor to '
                      'ensure accuracy and ease of mind.',
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: 'Call a Doctor',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CallDoctorPage()),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              PrimaryButton(
                label: closeLabel,
                variant: AppButtonVariant.ghost,
                onPressed: () =>
                    Navigator.of(context).popUntil((r) => r.isFirst),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$label: ',
            style: AppTypography.caption.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          Text(value, style: AppTypography.caption),
        ],
      ),
    );
  }
}

/// The report's one authored moment.
///
/// Three scans lead here, so the verdict settles in rather than appearing
/// already placed. Nothing else on this page animates — a second effect would
/// turn an arrival into decoration.
class _Arrival extends StatefulWidget {
  const _Arrival({required this.child, this.delay = Duration.zero});

  final Widget child;
  final Duration delay;

  @override
  State<_Arrival> createState() => _ArrivalState();
}

class _ArrivalState extends State<_Arrival>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.focal,
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    // Read here rather than in initState: the decision depends on MediaQuery,
    // and under reduced motion no timer should be scheduled at all — the
    // verdict is simply already arrived.
    if (AppMotion.isReduced(context)) {
      _controller.value = 1;
      return;
    }
    _begin();
  }

  Future<void> _begin() async {
    if (widget.delay > Duration.zero) {
      await Future<void>.delayed(widget.delay);
    }
    if (mounted) _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Reduced motion gets the result immediately. The verdict is the content;
    // it must never be gated behind an animation that was asked not to run.
    if (AppMotion.isReduced(context)) return widget.child;

    final curved = CurvedAnimation(
      parent: _controller,
      curve: AppMotion.decelerate,
    );

    return AnimatedBuilder(
      animation: curved,
      builder: (context, child) => Opacity(
        opacity: curved.value,
        child: Transform.translate(
          offset: Offset(0, (1 - curved.value) * 10),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

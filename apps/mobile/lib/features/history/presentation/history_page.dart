import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/app_services.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/history_entry.dart';
import '../../../data/models/risk_level.dart';
import '../../../data/repositories/pro_assessment_repository.dart';
import '../../test/presentation/start_test_page.dart';
import 'history_data.dart';
import 'history_detail_page.dart';

enum _Load { loading, data, error }

/// Matches `ui/main/History.png`: past tests grouped by day, each card with the
/// time, the verdict pill, pH, sperm count and viscosity, and a link to the
/// full report. The ZMEN device kit section and the disclaimer follow.
///
/// The data sources are injectable so tests need no Firebase: [historyStream]
/// is called once on mount and again on Retry, [fillMetrics] resolves an entry
/// that predates the stored metric fields (`DESIGN.md` §7 D7), [clock] replaces
/// the device clock and [onOpenEntry] replaces opening the report.
class HistoryPage extends StatefulWidget {
  const HistoryPage({
    super.key,
    this.historyStream,
    this.fillMetrics,
    this.clock,
    this.onOpenEntry,
  });

  final Stream<List<HistoryEntry>> Function()? historyStream;
  final Future<HistoryEntry> Function(HistoryEntry entry)? fillMetrics;
  final DateTime Function()? clock;
  final void Function(HistoryEntry entry)? onOpenEntry;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  ProAssessmentRepository get _repository =>
      AppServices.of(context).assessmentRepository;

  StreamSubscription<List<HistoryEntry>>? _subscription;
  _Load _load = _Load.loading;
  List<HistoryEntry> _entries = const [];

  /// Entries resolved through the fallback, by id. A failed lookup stores the
  /// entry unchanged so it is not requested again on every snapshot.
  final _resolved = <String, HistoryEntry>{};

  DateTime get _now => (widget.clock ?? DateTime.now)();

  bool _subscribed = false;

  ScaffoldMessengerState? _messenger;

  /// The refresh-failed notice is up, so the next snapshot should clear it.
  bool _noticeShown = false;

  /// An error stands over the entries on screen: the stale-data line offers
  /// Retry until the next good snapshot, whatever happens to the notice.
  bool _stale = false;

  /// A retry started from the stale-data line has not answered yet.
  bool _retrying = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
    // Not initState: AppServices is an inherited widget. Subscribed once.
    if (_subscribed) return;
    _subscribed = true;
    _subscribe();
  }

  @override
  void dispose() {
    if (_noticeShown) hideAppNoticeAfterDispose(_messenger);
    _subscription?.cancel();
    super.dispose();
  }

  void _subscribe() {
    _subscription?.cancel();
    final stream = (widget.historyStream ?? _repository.watchHistory)();
    _subscription = stream.listen(
      _onEntries,
      onError: _onError,
    );
  }

  /// With earlier data on screen the data stays and a notice offers Retry
  /// (ELE-107); with none, the error card takes the page.
  void _onError(Object _) {
    if (!mounted) return;
    if (_entries.isEmpty) {
      setState(() => _load = _Load.error);
      return;
    }
    setState(() {
      _stale = true;
      _retrying = false;
    });
    _noticeShown = true;
    showAppNotice(
      context,
      'Could not refresh your history.',
      actionLabel: 'Retry',
      onAction: _retry,
    );
  }

  void _retry() {
    if (_retrying) return;
    _clearNotice();
    // Earlier data stays visible while the new subscription connects.
    if (_entries.isEmpty) {
      setState(() => _load = _Load.loading);
    } else if (_stale) {
      setState(() => _retrying = true);
    }
    _subscribe();
  }

  void _clearNotice() {
    if (!_noticeShown) return;
    _noticeShown = false;
    hideAppNotice(context);
  }

  void _onEntries(List<HistoryEntry> entries) {
    if (!mounted) return;
    _clearNotice();
    setState(() {
      _entries = entries;
      _load = _Load.data;
      _stale = false;
      _retrying = false;
    });
    for (final e in entries) {
      if (e.hasMetrics || _resolved.containsKey(e.id)) continue;
      // Marked before the await so a second snapshot does not ask again.
      _resolved[e.id] = e;
      _resolve(e);
    }
  }

  Future<void> _resolve(HistoryEntry entry) async {
    try {
      final filled = await (widget.fillMetrics ?? _repository.withMetrics)(
        entry,
      );
      if (!mounted) return;
      setState(() => _resolved[entry.id] = filled);
    } catch (_) {
      // The card keeps showing dashes for the metrics it could not fetch.
    }
  }

  List<HistoryEntry> get _display => [
    for (final e in _entries) _resolved[e.id] ?? e,
  ];

  void _open(HistoryEntry entry) {
    final custom = widget.onOpenEntry;
    if (custom != null) return custom(entry);
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => HistoryDetailPage(entry: entry)));
  }

  // rootNavigator: the flow must sit above the shell, as on Home.
  void _startTest() => Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute(builder: (_) => const StartTestPage()));

  @override
  Widget build(BuildContext context) {
    final groups = groupByDay(_display, _now);

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: const AppTopBar(
        title: 'History',
        leading: TopBarLeading.backChevron,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageGutter,
            AppSpacing.md,
            AppSpacing.pageGutter,
            AppSpacing.xxl,
          ),
          children: [
            if (_stale && _load == _Load.data) ...[
              StaleDataLine(onRetry: _retry, busy: _retrying),
              const SizedBox(height: AppSpacing.sm),
            ],
            switch (_load) {
              _Load.loading => const _Skeletons(),
              _Load.error => _ErrorCard(onRetry: _retry),
              _Load.data when groups.isEmpty => _EmptyState(onTest: _startTest),
              _Load.data => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final group in groups) ...[
                    _DayHeader(group: group),
                    const SizedBox(height: AppSpacing.sm),
                    for (final entry in group.entries) ...[
                      _EntryCard(entry: entry, onOpen: () => _open(entry)),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    const SizedBox(height: AppSpacing.xs),
                  ],
                ],
              ),
            },
            const SizedBox(height: AppSpacing.lg),
            const _DeviceKitSection(),
            const SizedBox(height: AppSpacing.xl),
            const _Footer(),
          ],
        ),
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.group});

  final HistoryDay group;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
      child: Row(
        children: [
          Semantics(
            header: true,
            child: Text(
              dayLabel(group.day),
              style: AppTypography.titleSmall.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (group.isToday) ...[
            const SizedBox(width: AppSpacing.xs),
            const StatusPill(
              kind: StatusKind.normal,
              label: 'TODAY',
              size: StatusPillSize.compact,
            ),
          ],
        ],
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.entry, required this.onOpen});

  final HistoryEntry entry;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final kind = switch (RiskLevel.fromBadge(entry.resultBadge)) {
      RiskLevel.low => StatusKind.normal,
      RiskLevel.high => StatusKind.bphFlagged,
      RiskLevel.unknown => StatusKind.unknown,
    };
    final out = outliers(entry);
    final ph = entry.phLevel;
    final concentration = entry.spermConcentration;
    final viscosity = entry.viscosity;

    return KeyedSubtree(
      key: Key('history-entry-${entry.id}'),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      timeLabel(entry.createdAt),
                      style: AppTypography.titleSmall.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  StatusPill(kind: kind),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  child: Column(
                    children: [
                      MetricRow(
                        icon: Icons.science_outlined,
                        label: 'pH Level',
                        value: ph == null ? '-' : phLabel(ph),
                        muted: ph == null,
                        outlier: out.ph,
                      ),
                      MetricRow(
                        icon: Icons.bubble_chart,
                        label: 'Sperm count',
                        value: concentration == null
                            ? '-'
                            : trimmedNumber(concentration),
                        unit: concentration == null ? null : 'M/mL',
                        muted: concentration == null,
                        outlier: out.concentration,
                      ),
                      MetricRow(
                        icon: Icons.water_drop_outlined,
                        label: 'Viscosity',
                        value: viscosity == null
                            ? 'Not recorded'
                            : trimmedNumber(viscosity),
                        muted: viscosity == null,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Divider(height: 1, color: scheme.surfaceContainer),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(
                  right: AppSpacing.xs,
                  bottom: AppSpacing.md,
                ),
                child: TextButton(
                  onPressed: onOpen,
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.primary,
                    textStyle: AppTypography.button.copyWith(fontSize: 13),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('View report'),
                      Icon(Icons.chevron_right, size: 16),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeviceKitSection extends StatelessWidget {
  const _DeviceKitSection();

  @override
  Widget build(BuildContext context) {
    // Nothing in this codebase writes device-kit results, so the section
    // renders its empty state rather than being hidden.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
          child: Semantics(
            header: true,
            child: Text(
              'Zmen Device Kit Results',
              style: AppTypography.titleSmall,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        const InfoNote(
          text:
              'No device kit results. The ZMEN hardware kit does not sync '
              'with this app yet.',
        ),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.caption.copyWith(
      fontSize: 11,
      fontWeight: FontWeight.w500,
    );
    return Column(
      children: [
        Text(
          'Screening support only, not a diagnosis.',
          textAlign: TextAlign.center,
          style: style,
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          'Always consult a certified urologist or fertility specialist for '
          'clinical interpretation.',
          textAlign: TextAlign.center,
          style: style,
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onTest});

  final VoidCallback onTest;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: AppSpacing.lg),
        const IconCircle(icon: Icons.science_outlined, size: 56),
        const SizedBox(height: AppSpacing.sm),
        Text('No tests yet', style: AppTypography.titleSmall),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          'Your results will appear here after your first test.',
          textAlign: TextAlign.center,
          style: AppTypography.caption,
        ),
        const SizedBox(height: AppSpacing.md),
        PrimaryButton(
          label: 'Test Now',
          tone: PrimaryButtonTone.action,
          expand: false,
          onPressed: onTest,
        ),
      ],
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.errorContainer.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Column(
        children: [
          Text(
            'Could not load your history',
            style: AppTypography.button.copyWith(
              color: scheme.onErrorContainer,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          TonalButton(label: 'Retry', onPressed: onRetry, expand: false),
        ],
      ),
    );
  }
}

/// Card-shaped placeholders shown while history loads; no page spinner.
class _Skeletons extends StatelessWidget {
  const _Skeletons();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerLow;
    return Column(
      children: [
        for (var i = 0; i < 3; i++) ...[
          Container(
            key: Key('history-skeleton-$i'),
            height: 250,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}

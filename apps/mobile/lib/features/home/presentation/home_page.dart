import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/app_services.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/history_entry.dart';
import '../../../data/repositories/pro_assessment_repository.dart';
import '../../profile/presentation/profile_avatar.dart';
import '../../../data/models/user_profile.dart';
import '../../profile/presentation/profile_summary.dart';
import '../../test/presentation/start_test_page.dart';
import 'home_data.dart';
import 'trend_card.dart';
import 'week_strip.dart';

enum _Load { loading, data, error }

/// Matches `ui/main/Home.png`: greeting and avatar, week calendar, "Last
/// Check N days ago", the Test Now / Buy Testing Kit / Consult a Doctor
/// actions, then pH and concentration trends from the history entries.
///
/// The data sources are injectable so tests need no Firebase: [historyStream]
/// is called once on mount and again on Retry, [fillMetrics] resolves an entry
/// that predates the stored metric fields (`DESIGN.md` §7 D7), [userName] and
/// [clock] replace the signed-in user and the device clock. Name and avatar
/// come from the shared profile summary, the same one Settings shows;
/// [userName] is only its fallback and [profileNameStream] replaces the
/// Firestore profile.
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    this.historyStream,
    this.fillMetrics,
    this.userName,
    this.profileNameStream,
    this.profileStream,
    this.clock,
    this.onOpenCare,
    this.onOpenHistory,
    this.onOpenSettings,
  });

  final Stream<List<HistoryEntry>> Function()? historyStream;
  final Future<HistoryEntry> Function(HistoryEntry entry)? fillMetrics;
  final String? userName;
  final Stream<String?>? profileNameStream;

  /// Replaces the stored profile (name and avatar) in tests.
  final Stream<UserProfile?>? profileStream;
  final DateTime Function()? clock;

  /// Switches the shell to the Care tab. Without it, Consult a Doctor does
  /// nothing visible, so the shell always provides it.
  final VoidCallback? onOpenCare;

  /// Switches the shell to the History tab, exactly like tapping it in the
  /// navigation bar. Pushing History inside the Home tab left Home showing
  /// History after a tab switch (ELE-105), so without it View all does nothing
  /// visible and the shell always provides it.
  final VoidCallback? onOpenHistory;

  /// Switches the shell to the Settings tab (the avatar), for the same reason
  /// as [onOpenHistory].
  final VoidCallback? onOpenSettings;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  /// How many entries Home loads: enough for the week strip to reach back a
  /// couple of months. Only the newest [_metricsLimit] get a metrics lookup.
  static const _historyLimit = 60;

  /// Entries older than these are only used by the calendar, so they never cost
  /// the extra `pro_assessments` read of the metrics fallback.
  static const _metricsLimit = 8;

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
    final stream = (widget.historyStream ?? _defaultStream)();
    _subscription = stream.listen(_onEntries, onError: _onError);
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

  Stream<List<HistoryEntry>> _defaultStream() =>
      _repository.watchHistory(limit: _historyLimit);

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
    for (final e in entries.take(_metricsLimit)) {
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
      // Leave the entry out of the charts; the calendar and Last Check do not
      // need its metrics.
    }
  }

  List<HistoryEntry> get _display => [
    for (final e in _entries) _resolved[e.id] ?? e,
  ];

  // rootNavigator: the flow must sit above the shell, not inside the Home tab.
  // Pushed into the tab it keeps the navigation bar visible, and tapping Home
  // mid-scan pops the whole test without the exit confirmation PhaseHeader
  // exists to enforce.
  void _startTest() => Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute(builder: (_) => const StartTestPage()));

  @override
  Widget build(BuildContext context) {
    final now = _now;
    final entries = _display;
    final phEntries = latestWith(entries, (e) => e.phLevel);
    final concEntries = latestWith(entries, (e) => e.spermConcentration);
    final hasHistory = _load == _Load.data && entries.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.surfaceContainerLowest,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageGutter,
            AppSpacing.md,
            AppSpacing.pageGutter,
            AppSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProfileSummaryBuilder(
                fallbackName: widget.userName,
                nameStream: widget.profileNameStream,
                profileStream: widget.profileStream,
                builder: (context, summary) => _Header(
                  greeting: greetingFor(now),
                  summary: summary,
                  onAvatar: widget.onOpenSettings,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              WeekStrip(
                today: now,
                testDays: _load == _Load.data ? testDays(entries, now) : {},
              ),
              const SizedBox(height: AppSpacing.xl),
              switch (_load) {
                _Load.loading => const _Skeleton(height: 150),
                _Load.error => _ErrorCard(onRetry: _retry),
                _Load.data when entries.isEmpty => _EmptyState(
                  onTest: _startTest,
                ),
                _Load.data => _LastCheck(
                  days: daysSinceLastCheck(entries, now)!,
                ),
              },
              if (_stale && _load == _Load.data) ...[
                const SizedBox(height: AppSpacing.xs),
                StaleDataLine(onRetry: _retry, busy: _retrying),
              ],
              const SizedBox(height: AppSpacing.xl),
              _Actions(onTest: _startTest, onConsult: widget.onOpenCare),
              if (_load == _Load.loading) ...[
                const SizedBox(height: AppSpacing.xl),
                const _Skeleton(height: 230),
                const SizedBox(height: AppSpacing.md),
                const _Skeleton(height: 230),
              ],
              if (hasHistory) ...[
                // The header is 12 px taller than its text (a 48 px tap target),
                // so each side gives 6 px back to keep the page where it was.
                const SizedBox(height: AppSpacing.xxl - 6),
                _HistoryHeader(onViewAll: widget.onOpenHistory),
                const SizedBox(height: AppSpacing.sm - 6),
                if (phEntries.isNotEmpty) TrendCard.ph(context, phEntries),
                if (phEntries.isNotEmpty && concEntries.isNotEmpty)
                  const SizedBox(height: AppSpacing.md),
                if (concEntries.isNotEmpty)
                  TrendCard.concentration(context, concEntries),
                const SizedBox(height: AppSpacing.sm),
                // The trends are results, so they carry the same disclaimer
                // as the report.
                Center(
                  child: Text(
                    'Screening support only, not a diagnosis.',
                    style: AppTypography.caption,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.greeting,
    required this.summary,
    required this.onAvatar,
  });

  final String greeting;
  final ProfileSummary summary;
  final VoidCallback? onAvatar;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Semantics(
          button: true,
          label: 'Account settings',
          excludeSemantics: true,
          child: GestureDetector(
            key: const Key('home-avatar'),
            onTap: onAvatar,
            child: ProfileAvatar(
              initials: summary.initials,
              avatarId: summary.avatarId,
              size: 48,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                style: AppTypography.titleSmall.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                summary.title ?? 'User',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body.copyWith(
                  fontSize: 16,
                  height: 1.2,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LastCheck extends StatelessWidget {
  const _LastCheck({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    final label = AppTypography.button.copyWith(
      fontSize: 13,
      color: AppColors.onSurface,
    );
    // Tight leading: the 64 px numeral otherwise floats between its labels.
    final display = AppTypography.display.copyWith(height: 1.1);
    // "Today" is smaller than the numeral (ELE-136, user decision).
    final today = display.copyWith(fontSize: 40);
    return Center(
      child: Column(
        children: [
          Text('Last Check:', style: label),
          const SizedBox(height: AppSpacing.xxs),
          if (days == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              // Scales down rather than wrapping inside the word on a narrow,
              // enlarged screen.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Today', style: today, maxLines: 1),
              ),
            )
          else ...[
            Text('$days', style: display),
            Text(days == 1 ? 'day ago' : 'days ago', style: label),
          ],
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.onTest, required this.onConsult});

  final VoidCallback onTest;
  final VoidCallback? onConsult;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final primaryAction = context.zmen.primaryAction;

    final tiles = [
      _ActionTile(
        onTap: onTest,
        icon: Icons.science_outlined,
        title: 'Test Now',
        subtitle: 'Guided analysis',
        background: primaryAction,
        foreground: Colors.white,
        outline: null,
        shadow: true,
      ),
      // Not available yet (ELE-101): neutral and inert, no route.
      _ActionTile(
        onTap: null,
        icon: Icons.shopping_bag_outlined,
        title: 'Buy Testing Kit',
        subtitle: 'Coming soon',
        semanticsLabel: 'Buy Testing Kit, coming soon, disabled',
        // Material disabled convention: neutral grey container and
        // 38% content, so it reads as muted next to Test Now.
        background: scheme.onSurface.withValues(alpha: 0.12),
        foreground: scheme.onSurface.withValues(alpha: 0.38),
        outline: null,
      ),
    ];

    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final halfWidth = (constraints.maxWidth - AppSpacing.sm) / 2;
            final sideBySide = tiles.every(
              (tile) => tile.wordsFit(context, halfWidth),
            );
            if (!sideBySide) {
              // A title word is wider than the room beside the icon in a
              // half-width tile (large text scale): stack the tiles so each
              // gets the full width and no word breaks inside.
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  tiles[0],
                  const SizedBox(height: AppSpacing.sm),
                  tiles[1],
                ],
              );
            }
            return Row(
              // Compact like Home.png: each tile is as tall as its own content.
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: tiles[0]),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: tiles[1]),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        Semantics(
          button: true,
          label: 'Consult a Doctor',
          excludeSemantics: true,
          child: Material(
            color: scheme.surfaceContainerLowest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              side: BorderSide(color: scheme.surfaceContainerHigh),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onConsult,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.medical_services_outlined,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Consult a Doctor',
                            style: AppTypography.button.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
                          ),
                          Text(
                            'Get a Doctor Referral based on your results',
                            style: AppTypography.caption.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.onTap,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.semanticsLabel,
    required this.background,
    required this.foreground,
    required this.outline,
    this.shadow = false,
  });

  /// Null disables the tile: no tap, focus or accessibility activation.
  final VoidCallback? onTap;
  final IconData icon;
  final String title;
  final String subtitle;
  final String? semanticsLabel;
  final Color background;
  final Color foreground;
  final Color? outline;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      side: outline == null ? BorderSide.none : BorderSide(color: outline!),
    );
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticsLabel ?? title,
      excludeSemantics: true,
      child: Material(
        color: background,
        shape: shape,
        elevation: shadow ? 4 : 0,
        shadowColor: background.withValues(alpha: 0.35),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xs,
              vertical: _verticalPadding,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final available = _textRoom(
                  constraints.maxWidth + 2 * AppSpacing.xs,
                );
                final showSubtitle =
                    _fits(context, title, _titleStyle(foreground), available) &&
                    _fits(
                      context,
                      subtitle,
                      _subtitleStyle(foreground),
                      available,
                    );
                // 48 dp tap target when the subtitle is dropped.
                return ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: _minTapTarget - 2 * _verticalPadding,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: _iconSize, color: foreground),
                      const SizedBox(width: AppSpacing.xxs),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Wraps between words at its natural size once the
                            // subtitle is gone: never smaller than at 393 x1.0.
                            Text(title, style: _titleStyle(foreground)),
                            if (showSubtitle)
                              Text(subtitle, style: _subtitleStyle(foreground)),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  static const double _iconSize = 24;
  static const double _minTapTarget = 48;

  /// About 60 px tall at 393 x1.0 with the subtitle (ELE-136, user decision).
  static const double _verticalPadding = 13;

  /// Width left for the text beside the icon in a tile [tileWidth] wide.
  static double _textRoom(double tileWidth) =>
      tileWidth - 2 * AppSpacing.xs - _iconSize - AppSpacing.xxs;

  /// True when every word of the title fits on one line beside the icon in a
  /// tile [tileWidth] wide, so the title can wrap between words only.
  bool wordsFit(BuildContext context, double tileWidth) {
    final room = _textRoom(tileWidth);
    final style = _titleStyle(foreground);
    return title.split(' ').every((word) => _fits(context, word, style, room));
  }

  static TextStyle _titleStyle(Color foreground) =>
      AppTypography.button.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        height: 1.25,
        color: foreground,
      );

  TextStyle _subtitleStyle(Color foreground) => AppTypography.caption.copyWith(
    fontSize: 11,
    // Already muted when the tile is disabled.
    color: onTap == null ? foreground : foreground.withValues(alpha: 0.75),
  );

  /// True when [text] fits on one line in [width] at the current text scale.
  static bool _fits(
    BuildContext context,
    String text,
    TextStyle style,
    double width,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final fits = painter.width <= width;
    painter.dispose();
    return fits;
  }
}

class _HistoryHeader extends StatelessWidget {
  const _HistoryHeader({required this.onViewAll});

  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text('History', style: AppTypography.titleSmall),
            ),
          ),
          InkWell(
            onTap: onViewAll,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(
                widthFactor: 1,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View all',
                      style: AppTypography.button.copyWith(
                        fontSize: 13,
                        color: primary,
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 16, color: primary),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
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
        const IconCircle(icon: Icons.science_outlined, size: 56),
        const SizedBox(height: AppSpacing.sm),
        Text('No tests yet', style: AppTypography.titleSmall),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          'Your results and trends will appear here after your first test.',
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

/// Card-shaped placeholder shown while history loads; no page spinner.
class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('home-skeleton'),
      height: height,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
      ),
    );
  }
}

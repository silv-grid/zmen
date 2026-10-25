import 'package:flutter/material.dart';

import '../../../core/services/app_services.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/risk_level.dart';
import '../../doctor/domain/facility_relevance.dart';
import '../../doctor/domain/facility_repository.dart';
import '../../doctor/domain/location_service.dart';
import '../../doctor/domain/facility.dart';
import '../../doctor/presentation/call_doctor_page.dart';
import '../../doctor/presentation/facility_map_card.dart';
import '../../doctor/presentation/find_hospital_page.dart';
import '../domain/test_flow_state.dart';
import '../domain/who_reference.dart';

/// Reports (`ui/main/Reports.png`): date, verdict card, the biomarker
/// breakdown against WHO 2021, the not-a-diagnosis note and Recommended
/// Actions. Also used by History for a reopened report.
class TestResultPage extends StatelessWidget {
  const TestResultPage({
    super.key,
    required this.flowState,
    required this.classificationResult,
    this.saveError,
    this.date,
    this.closeLabel = 'Back to Home',
    this.locationService,
    this.facilityRepository,
  });

  final TestFlowState flowState;
  final String classificationResult;
  final String? saveError;

  /// When the test was taken. Null means just now; History passes the stored
  /// timestamp so a reopened report does not show today's date.
  final DateTime? date;

  final String closeLabel;

  /// Default to the fakes until ELE-54, like [FindHospitalPage].
  final LocationService? locationService;
  final FacilityRepository? facilityRepository;

  /// Reports uses the thresholds of `docs/SCORING.md` (D1, D2), the same
  /// numbers [WhoReference] judges by.
  static const _phThreshold = 7.2;
  static const _concentrationThreshold = 16.0;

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
    final phNormal = phLevel == null
        ? null
        : metrics.firstWhere((m) => m.parameter == 'pH Level').isNormal;
    final concentrationNormal = concentration == null
        ? null
        : metrics
              .firstWhere((m) => m.parameter == 'Sperm Concentration')
              .isNormal;

    final screening = ScreeningContext(
      risk: _risk,
      phAbnormal: phNormal == false,
      concentrationAbnormal: concentrationNormal == false,
    );
    final reopened = date != null;
    void leave() => reopened
        ? Navigator.of(context).maybePop()
        : Navigator.of(context).popUntil((r) => r.isFirst);

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppTopBar(title: 'Reports', onLeading: leave),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageGutter,
            AppSpacing.sm,
            AppSpacing.pageGutter,
            AppSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DateRow(date: date ?? DateTime.now()),
              const SizedBox(height: AppSpacing.md),
              _VerdictCard(risk: _risk),
              const SizedBox(height: AppSpacing.sectionGap),
              Text('Biomarker Breakdown', style: AppTypography.headingMedium),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'WHO 2021 Clinical Reference Standard',
                style: AppTypography.caption,
              ),
              const SizedBox(height: AppSpacing.md),
              _PhCard(value: phLevel, normal: phNormal),
              const SizedBox(height: AppSpacing.cardGap),
              _ConcentrationCard(
                value: concentration,
                normal: concentrationNormal,
              ),
              const SizedBox(height: AppSpacing.cardGap),
              _ViscosityCard(value: viscosity),
              if (saveError != null) _SaveErrorNotice(message: saveError!),
              const SizedBox(height: AppSpacing.cardGap),
              const InfoNote(
                icon: Icons.shield_outlined,
                iconColor: AppColors.primary,
                text:
                    'Each metric is compared with the WHO 2021 reference on '
                    'its own, independently of the screening model. '
                    'Screening support only, not a diagnosis. Please talk to '
                    'a doctor about your results.',
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              Text('Recommended Actions', style: AppTypography.headingMedium),
              const SizedBox(height: AppSpacing.md),
              PrimaryButton.plain(
                label: 'Find Nearby Urologists & Clinics',
                icon: Icons.navigation_outlined,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => FindHospitalPage(
                      screeningContext: screening,
                      locationService: locationService,
                      facilityRepository: facilityRepository,
                    ),
                  ),
                ),
              ),
              _NearestClinic(
                screening: screening,
                location:
                    locationService ?? AppServices.of(context).locationService,
                repository:
                    facilityRepository ??
                    AppServices.of(context).facilityRepository,
              ),
              const SizedBox(height: AppSpacing.cardGap),
              PrimaryButton(
                label: 'Call a Doctor',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CallDoctorPage(
                      screeningContext: screening,
                      locationService: locationService,
                      facilityRepository: facilityRepository,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              PrimaryButton(
                label: closeLabel,
                variant: AppButtonVariant.ghost,
                onPressed: () =>
                    Navigator.of(context).popUntil((r) => r.isFirst),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Always consult a certified urologist or fertility '
                'specialist for clinical interpretation.',
                textAlign: TextAlign.center,
                style: AppTypography.caption.copyWith(fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateRow extends StatelessWidget {
  const _DateRow({required this.date});

  final DateTime date;

  static const _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const _months = [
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

  String get _text {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour < 12 ? 'AM' : 'PM';
    return '${_days[date.weekday - 1]}, ${_months[date.month - 1]} '
        '${date.day}, ${date.year} \u2022 $hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          Icons.calendar_today_outlined,
          size: 16,
          color: AppColors.onSurfaceVariant,
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            _text,
            style: AppTypography.titleSmall.copyWith(fontSize: 16),
          ),
        ),
      ],
    );
  }
}

class _VerdictCard extends StatelessWidget {
  const _VerdictCard({required this.risk});

  final RiskLevel risk;

  @override
  Widget build(BuildContext context) {
    final (icon, tone, kind, title, body) = switch (risk) {
      RiskLevel.low => (
        Icons.verified_outlined,
        IconCircleTone.primary,
        StatusKind.normal,
        'Normal Screening Result',
        'The screening model found no sign of BPH in this sample. '
            'Biomarkers are compared with WHO 2021 reference values below.',
      ),
      RiskLevel.high => (
        Icons.warning_amber_rounded,
        IconCircleTone.danger,
        StatusKind.bphFlagged,
        'BPH Flagged',
        'The screening model flagged this sample for possible BPH. This is '
            'not a diagnosis. Consider discussing it with a doctor.',
      ),
      RiskLevel.unknown => (
        Icons.help_outline,
        IconCircleTone.tonal,
        StatusKind.unknown,
        'Result could not be classified',
        'The sample could not be classified. Consider repeating the test, '
            'and talk to a doctor if you are concerned.',
      ),
    };

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Arrival(
            child: IconCircle(icon: icon, tone: tone, size: 48),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _Arrival(
              // Just behind the glyph, so the verdict reads as one arrival
              // rather than two things appearing at once.
              delay: const Duration(milliseconds: 90),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatusPill(kind: kind),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    title,
                    style: AppTypography.headingMedium.copyWith(
                      fontSize: 20,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    body,
                    style: AppTypography.caption.copyWith(height: 1.5),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Icon circle, title, subtitle and an optional status pill: the head of
/// every biomarker card.
class _BiomarkerHead extends StatelessWidget {
  const _BiomarkerHead({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.normal,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  /// Null draws no pill (viscosity has no reference, or nothing was recorded).
  final bool? normal;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconCircle(icon: icon, size: 44),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTypography.titleSmall.copyWith(fontSize: 15),
              ),
              const SizedBox(height: 2),
              Text(subtitle, style: AppTypography.caption),
            ],
          ),
        ),
        if (normal != null) ...[
          const SizedBox(width: AppSpacing.xs),
          normal!
              ? const StatusPill(kind: StatusKind.normal)
              : const StatusPill(kind: StatusKind.bphFlagged, label: 'Low'),
        ],
      ],
    );
  }
}

class _BigValue extends StatelessWidget {
  const _BigValue({required this.value, required this.unit});

  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(value, style: AppTypography.metric),
        const SizedBox(width: AppSpacing.xs),
        Text(unit, style: AppTypography.caption),
      ],
    );
  }
}

class _NotRecorded extends StatelessWidget {
  const _NotRecorded();

  @override
  Widget build(BuildContext context) =>
      Text('Not recorded', style: AppTypography.subheading);
}

class _PhCard extends StatelessWidget {
  const _PhCard({required this.value, required this.normal});

  final double? value;
  final bool? normal;

  @override
  Widget build(BuildContext context) {
    final v = value;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _BiomarkerHead(
            icon: Icons.science_outlined,
            title: 'pH Level',
            subtitle: 'Reference: >= ${TestResultPage._phThreshold}',
            normal: normal,
          ),
          const SizedBox(height: AppSpacing.md),
          if (v == null)
            const _NotRecorded()
          else ...[
            _BigValue(value: v.toStringAsFixed(1), unit: 'pH Units'),
            const SizedBox(height: AppSpacing.sm),
            RangeBar(
              value: v,
              min: 6.8,
              max: 8.4,
              referenceStart: TestResultPage._phThreshold,
              caretMarker: true,
              markerLabel: v.toStringAsFixed(1),
              startCaption: '6.8 Acidic',
              endCaption: '8.4 Alkaline',
              semanticLabel: 'pH ${v.toStringAsFixed(1)}',
            ),
          ],
        ],
      ),
    );
  }
}

class _ConcentrationCard extends StatelessWidget {
  const _ConcentrationCard({required this.value, required this.normal});

  final double? value;
  final bool? normal;

  @override
  Widget build(BuildContext context) {
    final v = value;
    const limit = 'Threshold: 16 M/mL';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _BiomarkerHead(
            icon: Icons.bubble_chart_outlined,
            title: 'Sperm Concentration',
            subtitle: 'Lower limit: >= 16 M/mL',
            normal: normal,
          ),
          const SizedBox(height: AppSpacing.md),
          if (v == null)
            const _NotRecorded()
          else ...[
            _BigValue(value: v.toStringAsFixed(0), unit: 'Million / mL'),
            const SizedBox(height: AppSpacing.sm),
            RangeBar.progress(
              value: v,
              max: 60,
              threshold: TestResultPage._concentrationThreshold,
              semanticLabel: '${v.toStringAsFixed(0)} million per millilitre',
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(limit, style: AppTypography.caption),
          ],
        ],
      ),
    );
  }
}

class _ViscosityCard extends StatelessWidget {
  const _ViscosityCard({required this.value});

  final double? value;

  @override
  Widget build(BuildContext context) {
    final v = value;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _BiomarkerHead(
            icon: Icons.water_drop_outlined,
            title: 'Viscosity Assessment',
            subtitle: 'Recorded on a 0-100 scale',
          ),
          const SizedBox(height: AppSpacing.md),
          InfoNote.custom(
            icon: Icons.straighten_outlined,
            child: Text(
              v == null ? 'Not recorded' : '${v.toStringAsFixed(0)} / 100',
              style: AppTypography.titleSmall.copyWith(fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}

/// The closest facility the screening points to. Reads the permission status
/// only: this page never asks for location (the user opted in on Find a
/// Hospital, or did not). Anything short of a clean result draws nothing.
class _NearestClinic extends StatefulWidget {
  const _NearestClinic({
    required this.screening,
    required this.location,
    required this.repository,
  });

  final ScreeningContext screening;
  final LocationService location;
  final FacilityRepository repository;

  @override
  State<_NearestClinic> createState() => _NearestClinicState();
}

class _NearestClinicState extends State<_NearestClinic> {
  Facility? _facility;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      if (await widget.location.status() != LocationStatus.granted) return;
      final here = await widget.location.current();
      final found = await widget.repository.findNearby(
        FacilityQuery(lat: here.lat, lon: here.lon),
      );
      final filter = defaultFilterFor(widget.screening);
      final relevant = found.where((f) => matches(f, filter));
      if (!mounted || relevant.isEmpty) return;
      setState(() => _facility = relevant.first);
    } on Object {
      // A report is not the place for a map error; Find a Hospital has the
      // proper states.
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = _facility;
    if (f == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.cardGap),
      child: AppCard(
        key: const Key('nearest-clinic-card'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => FindHospitalPage(
              screeningContext: widget.screening,
              locationService: widget.location,
              facilityRepository: widget.repository,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.local_hospital, size: 18, color: scheme.primary),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Nearest Clinic',
                    style: AppTypography.titleSmall,
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: 2,
                    ),
                    child: Text(
                      facilityDistanceLabel(f),
                      style: AppTypography.caption.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                IconCircle(icon: facilityTypeIcon(f.type), size: 48),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        f.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleSmall,
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        facilityTypeLabel(f.type),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Tells the user the history write failed, once, as a notice. Draws nothing.
class _SaveErrorNotice extends StatefulWidget {
  const _SaveErrorNotice({required this.message});

  final String message;

  @override
  State<_SaveErrorNotice> createState() => _SaveErrorNoticeState();
}

class _SaveErrorNoticeState extends State<_SaveErrorNotice> {
  @override
  void initState() {
    super.initState();
    // After the first frame: a notice needs the page's messenger in place.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showAppNotice(context, widget.message);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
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

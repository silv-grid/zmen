import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../../core/services/app_services.dart';
import '../../../core/services/facility_actions.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/facility.dart';
import '../domain/facility_relevance.dart';
import '../domain/facility_repository.dart';
import '../domain/location_service.dart';
import 'facility_map_card.dart';
import 'facility_skeletons.dart';
import 'fetch_state_cards.dart';
import 'find_hospital_page.dart';
import 'location_gate.dart';

/// Only `type == doctor` facilities, nearest first. With a [context] whose
/// default chip is not All Nearby, the doctors that match it come first and
/// the rest follow; nothing is hidden (contract §5, §8).
List<Facility> orderDoctors(List<Facility> all, ScreeningContext? context) {
  final doctors = [
    for (final f in all)
      if (f.type == FacilityType.doctor) f,
  ];
  final filter = defaultFilterFor(context);
  if (filter == FacilityFilter.allNearby) return doctors;
  return [
    for (final f in doctors)
      if (matches(f, filter)) f,
    for (final f in doctors)
      if (!matches(f, filter)) f,
  ];
}

/// Call a Doctor (`ui/others/Call a Doctor.png`): real nearby doctors from
/// OpenStreetMap (contract §8) instead of the design's telehealth specialist,
/// then the phone dialer and the way to the hospital list.
class CallDoctorPage extends StatelessWidget {
  const CallDoctorPage({
    super.key,
    this.facilityRepository,
    this.locationService,
    this.tileProvider,
    this.screeningContext,
    this.onCall,
    this.onOpenDialer,
  });

  /// Default to the fakes until ELE-54 swaps in the Overpass repository.
  final FacilityRepository? facilityRepository;
  final LocationService? locationService;

  /// Passed on to Find a Hospital; tests stub it so no tile is requested.
  final TileProvider? tileProvider;

  /// Orders the doctors by relevance; null when opened from the Care tab or
  /// Settings.
  final ScreeningContext? screeningContext;

  /// Defaults to dialing the doctor's number with the phone's dialer.
  final void Function(Facility facility)? onCall;
  final VoidCallback? onOpenDialer;

  void _call(BuildContext context, Facility f) {
    final handler = onCall;
    if (handler != null) return handler(f);
    callFacility(context, f);
  }

  @override
  Widget build(BuildContext context) {
    final repository =
        facilityRepository ?? AppServices.of(context).facilityRepository;
    final location = locationService ?? AppServices.of(context).locationService;
    final scheme = Theme.of(context).colorScheme;
    // The PNG's "Call Telehealth Specialist Now" slot: there is no telehealth,
    // so it opens the phone's own dialer (D4).
    final dialer = PrimaryButton(
      key: const Key('dialer-button'),
      label: 'Open phone dialer',
      icon: Icons.phone_outlined,
      onPressed: onOpenDialer ?? () => openDialer(context),
    );
    // In the permission panel the grant button is the primary action, so the
    // dialer there is the outlined secondary one.
    final panelDialer = PrimaryButton.outlined(
      key: const Key('dialer-button'),
      label: 'Open phone dialer',
      icon: Icons.phone_outlined,
      onPressed: onOpenDialer ?? () => openDialer(context),
    );

    return Scaffold(
      appBar: const AppTopBar(title: 'Call A Doctor'),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageGutter,
            AppSpacing.lg,
            AppSpacing.pageGutter,
            AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Direct Clinical Consultation',
                style: AppTypography.heading,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                // The PNG promises telehealth with board-certified urologists;
                // there is no such service (D4).
                'Find doctors near you and call them directly. '
                'Screening support only, not a diagnosis.',
                style: AppTypography.body.copyWith(
                  fontSize: 16,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              LocationGate(
                service: location,
                panelFooter: panelDialer,
                loadingBuilder: (_) => const DoctorsCardSkeleton(),
                grantedBuilder: (context, position) => _NearbyDoctors(
                  key: ValueKey(position),
                  position: position,
                  repository: repository,
                  screeningContext: screeningContext,
                  onCall: (f) => _call(context, f),
                  dialer: dialer,
                ),
              ),
              const SizedBox(height: AppSpacing.cardGap),
              _NavRow(
                key: const Key('hospital-row'),
                icon: Icons.add_box_outlined,
                tone: IconCircleTone.tertiarySoft,
                title: 'Find Nearby Clinics & Hospitals',
                subtitle: 'Locate clinics and hospitals near you.',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => FindHospitalPage(
                      facilityRepository: repository,
                      locationService: location,
                      tileProvider: tileProvider,
                      screeningContext: screeningContext,
                      onCall: onCall,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const InfoNote(
                text:
                    'Listings come from OpenStreetMap and may be incomplete. '
                    'Always confirm details with the doctor or facility. '
                    'Screening support only, not a diagnosis.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fetches once for a position and shows the doctors card, or the loading,
/// error or empty state in its place.
class _NearbyDoctors extends StatefulWidget {
  const _NearbyDoctors({
    super.key,
    required this.position,
    required this.repository,
    required this.screeningContext,
    required this.onCall,
    required this.dialer,
  });

  final LatLon position;
  final FacilityRepository repository;
  final ScreeningContext? screeningContext;
  final void Function(Facility facility) onCall;
  final Widget dialer;

  @override
  State<_NearbyDoctors> createState() => _NearbyDoctorsState();
}

class _NearbyDoctorsState extends State<_NearbyDoctors> {
  /// Doctors shown before "Show all".
  static const _collapsedCount = 3;

  /// The default `findNearby` radius, so the copy and the query agree.
  late final FacilityQuery _query = FacilityQuery(
    lat: widget.position.lat,
    lon: widget.position.lon,
  );

  List<Facility> _doctors = const [];
  FacilityErrorKind? _error;
  bool _loading = true;
  bool _showAll = false;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  /// A retry keeps the error card up, with a busy Retry, until the result
  /// comes in; the skeleton is for the first load.
  Future<void> _fetch() async {
    setState(() => _loading = true);
    try {
      final found = await widget.repository.findNearby(_query);
      if (!mounted) return;
      setState(() {
        _doctors = orderDoctors(found, widget.screeningContext);
        _loading = false;
        _error = null;
      });
    } on FacilityException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.kind;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _error == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FacilityLoadingHint(),
          DoctorsCardSkeleton(
            key: const Key('facility-list-skeleton'),
            footer: widget.dialer,
          ),
        ],
      );
    }
    if (_error case final kind?) {
      return Column(
        children: [
          FacilityErrorCard(kind: kind, onRetry: _fetch, retrying: _loading),
          const SizedBox(height: AppSpacing.cardGap),
          widget.dialer,
        ],
      );
    }
    if (_doctors.isEmpty) {
      return AppCard(
        key: const Key('doctors-empty'),
        child: Column(
          children: [
            const IconCircle(icon: Icons.search_off_outlined),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'No doctors found within ${_query.radiusKm.round()} km',
              style: AppTypography.titleSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Call a doctor you know, or look for a clinic or hospital '
              'below.',
              style: AppTypography.caption,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            widget.dialer,
          ],
        ),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final shown = _showAll || _doctors.length <= _collapsedCount
        ? _doctors
        : _doctors.take(_collapsedCount).toList();
    return AppCard(
      key: const Key('doctors-card'),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconCircle(
                icon: Icons.phone_in_talk_outlined,
                tone: IconCircleTone.primary,
                size: 48,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'NEARBY CARE',
                      style: AppTypography.overline.copyWith(
                        color: scheme.primary,
                      ),
                    ),
                    Text(
                      'Nearby Doctors',
                      style: AppTypography.headingMedium.copyWith(fontSize: 20),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          for (final f in shown) ...[
            _DoctorRow(
              key: Key('doctor-row-${f.id}'),
              doctor: f,
              onCall: telUri(f.phone) == null ? null : () => widget.onCall(f),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          if (_doctors.length > shown.length) ...[
            TonalButton(
              label: 'Show all ${_doctors.length}',
              onPressed: () => setState(() => _showAll = true),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          widget.dialer,
        ],
      ),
    );
  }
}

String _specialtyLabel(Facility f) {
  if (f.specialties.isEmpty) return 'Doctor';
  return f.specialties
      .map(
        (s) => switch (s) {
          Specialty.urology => 'Urology',
          Specialty.andrology => 'Andrology',
          Specialty.fertility => 'Fertility',
          Specialty.general => 'General practice',
        },
      )
      .join(', ');
}

/// The PNG's doctor strip: name, specialty and distance from OSM, and Call
/// when OSM has a phone number. No photo, badge or availability (D4).
class _DoctorRow extends StatelessWidget {
  const _DoctorRow({super.key, required this.doctor, required this.onCall});

  final Facility doctor;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          children: [
            IconCircle(
              icon: facilityTypeIcon(FacilityType.doctor),
              tone: IconCircleTone.primary,
              size: 40,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doctor.name,
                    style: AppTypography.titleSmall.copyWith(fontSize: 14),
                  ),
                  Text(_specialtyLabel(doctor), style: AppTypography.caption),
                  const SizedBox(height: AppSpacing.xxs),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 14,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        facilityDistanceLabel(doctor),
                        style: AppTypography.caption,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (onCall != null) ...[
              const SizedBox(width: AppSpacing.xs),
              _CompactCallButton(onPressed: onCall!),
            ],
          ],
        ),
      ),
    );
  }
}

/// A white card row with an icon, two lines and a chevron in a light circle.
class _NavRow extends StatelessWidget {
  const _NavRow({
    super.key,
    required this.icon,
    required this.tone,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final IconCircleTone tone;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          IconCircle(icon: icon, tone: tone, size: 40),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  // One line at the default text size (the PNG); a larger
                  // size wraps instead of hiding the end of the title.
                  maxLines: MediaQuery.textScalerOf(context).scale(14) > 16
                      ? 2
                      : 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleSmall.copyWith(fontSize: 14),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(subtitle, style: AppTypography.caption),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              shape: BoxShape.circle,
            ),
            child: SizedBox.square(
              dimension: 32,
              child: Icon(
                Icons.chevron_right,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 36 dp filled pill so the doctor's name keeps the room; the shared 52 dp
/// buttons are for full-width actions.
class _CompactCallButton extends StatelessWidget {
  const _CompactCallButton({required this.onPressed});

  static const height = 36.0;

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // The pill stays 36 dp; the 48 dp box around it is the tap target and
    // announces as one button.
    return Semantics(
      button: true,
      label: 'Call',
      excludeSemantics: true,
      onTap: onPressed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: SizedBox(
          height: 48,
          child: Center(
            child: SizedBox(
              height: height,
              child: FilledButton.icon(
                onPressed: onPressed,
                icon: const Icon(Icons.call_outlined, size: 16),
                label: const Text('Call'),
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                  minimumSize: const Size(0, height),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                  textStyle: AppTypography.button.copyWith(fontSize: 13),
                  shape: const StadiumBorder(),
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/repositories/fake_facility_repository.dart';
import '../../../data/services/fake_location_service.dart';
import '../domain/facility.dart';
import '../domain/facility_relevance.dart';
import '../domain/facility_repository.dart';
import '../domain/location_service.dart';
import 'facility_map_card.dart';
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

  void _call(Facility f) {
    final handler = onCall;
    if (handler != null) return handler(f);
    final number = f.phone?.replaceAll(RegExp(r'[^\d+]'), '');
    if (number == null || number.isEmpty) return;
    launchUrl(Uri(scheme: 'tel', path: number));
  }

  @override
  Widget build(BuildContext context) {
    final repository = facilityRepository ?? FakeFacilityRepository();
    final location = locationService ?? FakeLocationService();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: const AppTopBar(title: 'Call A Doctor'),
      body: SingleChildScrollView(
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
              style: AppTypography.heading.copyWith(fontSize: 24),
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
              grantedBuilder: (context, position) => _NearbyDoctors(
                key: ValueKey(position),
                position: position,
                repository: repository,
                screeningContext: screeningContext,
                onCall: _call,
              ),
            ),
            const SizedBox(height: AppSpacing.cardGap),
            _NavRow(
              key: const Key('dialer-row'),
              icon: Icons.dialpad_outlined,
              tone: IconCircleTone.secondary,
              title: 'Open Phone Dialer',
              subtitle: 'Call a doctor, clinic or hospital you already know.',
              onTap: onOpenDialer ?? () => launchUrl(Uri.parse('tel:')),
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
  });

  final LatLon position;
  final FacilityRepository repository;
  final ScreeningContext? screeningContext;
  final void Function(Facility facility) onCall;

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

  Future<void> _fetch() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final found = await widget.repository.findNearby(_query);
      if (!mounted) return;
      setState(() {
        _doctors = orderDoctors(found, widget.screeningContext);
        _loading = false;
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
    if (_loading) return const FacilityListSkeleton();
    if (_error case final kind?) {
      return FacilityErrorCard(kind: kind, onRetry: _fetch);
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
      padding: const EdgeInsets.all(AppSpacing.lg),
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
              onCall: f.phone == null ? null : () => widget.onCall(f),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          if (_doctors.length > shown.length)
            TonalButton(
              label: 'Show all ${_doctors.length}',
              onPressed: () => setState(() => _showAll = true),
            ),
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
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          children: [
            IconCircle(
              icon: facilityTypeIcon(FacilityType.doctor),
              tone: IconCircleTone.primary,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doctor.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.titleSmall.copyWith(fontSize: 15),
                  ),
                  Text(
                    _specialtyLabel(doctor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption,
                  ),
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
              PrimaryButton(
                label: 'Call',
                icon: Icons.call_outlined,
                expand: false,
                onPressed: onCall,
              ),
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
          IconCircle(icon: icon, tone: tone, size: 48),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.titleSmall.copyWith(fontSize: 15),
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

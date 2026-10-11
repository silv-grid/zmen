import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/location_service.dart';

typedef LatLon = ({double lat, double lon});

/// Height of the map card in `ui/others/Find a Hospital.png`; the panels and
/// the loading skeleton keep at least this height so the page does not jump.
const double kLocationCardHeight = 190;

/// Decides what the Find a Hospital map slot shows (`docs/DESIGN.md` §5,
/// contract §4): [grantedBuilder] once location is granted and a fix is in,
/// otherwise a [LocationPermissionPanel].
///
/// Re-checks the permission when the app resumes, so coming back from system
/// settings updates the slot without a manual refresh.
class LocationGate extends StatefulWidget {
  const LocationGate({
    super.key,
    required this.service,
    required this.grantedBuilder,
    this.onBrowseWithoutLocation,
    this.panelFooter,
  });

  final LocationService service;
  final Widget Function(BuildContext context, LatLon position) grantedBuilder;

  /// Opens the map on Metro Manila for pan-and-search. The panel's secondary
  /// button is hidden when this is null.
  final VoidCallback? onBrowseWithoutLocation;

  /// Extra content at the bottom of the panel (Call a Doctor keeps its dialer
  /// button there).
  final Widget? panelFooter;

  @override
  State<LocationGate> createState() => _LocationGateState();
}

class _LocationGateState extends State<LocationGate>
    with WidgetsBindingObserver {
  /// Null while the first check runs.
  LocationPanelKind? _panel;
  LatLon? _position;
  bool _checking = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _run(() => widget.service.status());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _run(() => widget.service.status());
    }
  }

  /// Runs one check; ignored while another is in flight. [showLoading] swaps
  /// in the skeleton, which resume re-checks skip to avoid a flash.
  Future<void> _run(
    Future<LocationStatus> Function() getStatus, {
    bool showLoading = false,
  }) async {
    if (_busy) return;
    _busy = true;
    if (showLoading && !_checking) setState(() => _checking = true);
    LocationPanelKind? panel;
    LatLon? position;
    try {
      final status = await getStatus();
      if (status == LocationStatus.granted) {
        position = await widget.service.current();
      } else {
        panel = switch (status) {
          LocationStatus.denied => LocationPanelKind.denied,
          LocationStatus.deniedForever => LocationPanelKind.deniedForever,
          _ => LocationPanelKind.servicesOff,
        };
      }
    } catch (_) {
      panel = LocationPanelKind.error;
    }
    _busy = false;
    if (!mounted) return;
    setState(() {
      _checking = false;
      _panel = panel;
      _position = position;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) return const _LocationSkeleton();
    final position = _position;
    if (position != null) return widget.grantedBuilder(context, position);
    final kind = _panel ?? LocationPanelKind.error;
    final service = widget.service;
    return LocationPermissionPanel(
      kind: kind,
      onPrimary: switch (kind) {
        LocationPanelKind.denied => () => _run(() => service.request()),
        LocationPanelKind.deniedForever => service.openAppSettings,
        LocationPanelKind.servicesOff => service.openLocationSettings,
        LocationPanelKind.error => () => _run(
          () => service.status(),
          showLoading: true,
        ),
      },
      onBrowseWithoutLocation: widget.onBrowseWithoutLocation,
      footer: widget.panelFooter,
    );
  }
}

enum LocationPanelKind { denied, deniedForever, servicesOff, error }

/// The panel that replaces the map card when location is not usable.
class LocationPermissionPanel extends StatelessWidget {
  const LocationPermissionPanel({
    super.key,
    required this.kind,
    required this.onPrimary,
    this.onBrowseWithoutLocation,
    this.footer,
  });

  final LocationPanelKind kind;
  final VoidCallback onPrimary;
  final VoidCallback? onBrowseWithoutLocation;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final (icon, title, body, action) = switch (kind) {
      LocationPanelKind.denied => (
        Icons.location_off_outlined,
        'Find care near you',
        'Zmen uses your location to list nearby hospitals and clinics. '
            'It is sent to OpenStreetMap\'s Overpass service to find facilities.',
        'Allow location',
      ),
      LocationPanelKind.deniedForever => (
        Icons.location_disabled_outlined,
        'Location access is blocked',
        'Turn on location for Zmen in your phone\'s app settings to see '
            'facilities near you.',
        'Open app settings',
      ),
      LocationPanelKind.servicesOff => (
        Icons.location_searching,
        'Location is turned off',
        'Turn on location in your phone\'s settings to see facilities '
            'near you.',
        'Open location settings',
      ),
      LocationPanelKind.error => (
        Icons.error_outline,
        'Couldn\'t get your location',
        'Check that location is on and try again.',
        'Retry',
      ),
    };
    final browse = onBrowseWithoutLocation;

    return ConstrainedBox(
      key: const Key('location-permission-panel'),
      constraints: const BoxConstraints(minHeight: kLocationCardHeight),
      child: AppCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconCircle(
              icon: icon,
              tone: kind == LocationPanelKind.error
                  ? IconCircleTone.danger
                  : IconCircleTone.tonal,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              title,
              style: AppTypography.titleSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              body,
              style: AppTypography.caption,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            PrimaryButton(label: action, onPressed: onPrimary),
            if (browse != null) ...[
              const SizedBox(height: AppSpacing.xs),
              TonalButton(label: 'Browse the map instead', onPressed: browse),
            ],
            if (footer case final footer?) ...[
              const SizedBox(height: AppSpacing.xs),
              footer,
            ],
          ],
        ),
      ),
    );
  }
}

/// Map-card-shaped placeholder while the first status check runs. Static on
/// purpose: nothing to animate or settle in tests.
class _LocationSkeleton extends StatelessWidget {
  const _LocationSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('location-gate-loading'),
      height: kLocationCardHeight,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
      ),
    );
  }
}

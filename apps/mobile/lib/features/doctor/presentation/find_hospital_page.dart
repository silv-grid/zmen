import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/services/overpass_client.dart';
import '../domain/nearby_facility.dart';

/// Finds nearby hospitals and urology-tagged facilities via OpenStreetMap's
/// Overpass API, using the device's GPS. Not in either legacy repo — the
/// legacy `DoctorsListScreen` was a hardcoded list with no location logic
/// (docs/USER_FLOWS.md).
class FindHospitalPage extends StatefulWidget {
  const FindHospitalPage({super.key});

  @override
  State<FindHospitalPage> createState() => _FindHospitalPageState();
}

class _FindHospitalPageState extends State<FindHospitalPage> {
  final _overpass = OverpassClient();

  bool _loading = true;
  String? _error;
  List<NearbyFacility> _facilities = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final position = await _resolvePosition();
      final facilities = await _overpass.findNearby(
        lat: position.latitude,
        lon: position.longitude,
      );
      setState(() {
        _facilities = facilities;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<Position> _resolvePosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Location services are turned off on this device.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception(
        'Location permission is required to find nearby facilities.',
      );
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
      ),
    );
  }

  Future<void> _call(String phone) => launchUrl(Uri.parse('tel:$phone'));

  Future<void> _openMap(NearbyFacility facility) => launchUrl(
    Uri.parse(
      'geo:${facility.lat},${facility.lon}?q=${facility.lat},${facility.lon}(${Uri.encodeComponent(facility.name)})',
    ),
    mode: LaunchMode.externalApplication,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nearby Care'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: AppTypography.caption.copyWith(
                  color: AppColors.dangerOnLight,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              PrimaryButton(label: 'Try Again', onPressed: _load),
            ],
          ),
        ),
      );
    }

    if (_facilities.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.lg),
          child: Text(
            'No hospitals or urology-tagged facilities found nearby in '
            'OpenStreetMap data for this area.',
            textAlign: TextAlign.center,
            style: AppTypography.caption,
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: _facilities.length,
      itemBuilder: (context, index) => _FacilityCard(
        facility: _facilities[index],
        onCall: _call,
        onDirections: _openMap,
      ),
    );
  }
}

class _FacilityCard extends StatelessWidget {
  const _FacilityCard({
    required this.facility,
    required this.onCall,
    required this.onDirections,
  });

  final NearbyFacility facility;
  final void Function(String phone) onCall;
  final void Function(NearbyFacility facility) onDirections;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    facility.name,
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.secondary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    facility.category,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (facility.address != null) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(facility.address!, style: AppTypography.caption),
            ],
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: PrimaryButton(
                    label: 'Directions',
                    variant: AppButtonVariant.secondary,
                    onPressed: () => onDirections(facility),
                  ),
                ),
                if (facility.phone != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: PrimaryButton(
                      label: 'Call',
                      variant: AppButtonVariant.ghost,
                      onPressed: () => onCall(facility.phone!),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

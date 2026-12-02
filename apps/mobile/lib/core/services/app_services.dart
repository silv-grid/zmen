import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/repositories/overpass_facility_repository.dart';
import '../../data/repositories/pro_assessment_repository.dart';
import '../../data/services/geolocator_location_service.dart';
import '../../data/services/nominatim_address_lookup.dart';
import '../../features/doctor/domain/facility_repository.dart';
import '../../features/doctor/domain/location_service.dart';
import '../../features/profile/domain/address_lookup.dart';
import 'facility_actions.dart';

/// The app's shared services, provided once above the navigator by `ZmenApp`.
///
/// There is deliberately no fallback: a page built without an [AppServices]
/// ancestor fails loudly instead of quietly showing fake data. Tests provide
/// fakes by wrapping the page in an [AppServices].
class AppServices extends InheritedWidget {
  const AppServices({
    super.key,
    required this.facilityRepository,
    required this.locationService,
    required this.uriLauncher,
    required this.assessmentRepository,
    required this.addressLookup,
    required super.child,
  });

  /// The production implementations: live Overpass and the device's GPS.
  /// The only place the app picks them; `ZmenApp` calls each once.
  static FacilityRepository createRealFacilityRepository() =>
      OverpassFacilityRepository();
  static LocationService createRealLocationService() =>
      GeolocatorLocationService();
  static UriLauncher createRealUriLauncher() => launchUrl;
  static ProAssessmentRepository createRealAssessmentRepository() =>
      ProAssessmentRepository();
  static AddressLookup createRealAddressLookup() => NominatimAddressLookup();

  final FacilityRepository facilityRepository;
  final LocationService locationService;

  /// Opens `tel:` and `geo:` URIs; tests record instead of launching.
  final UriLauncher uriLauncher;

  /// Saves and reads the user's assessments and history timeline.
  final ProAssessmentRepository assessmentRepository;

  /// Reverse geocoding, to pre-fill an empty profile address (ELE-103).
  final AddressLookup addressLookup;

  static AppServices of(BuildContext context) {
    final services = context.dependOnInheritedWidgetOfExactType<AppServices>();
    assert(
      services != null,
      'No AppServices above this context. ZmenApp provides them; widget '
      'tests must wrap the page in an AppServices with fakes.',
    );
    return services!;
  }

  @override
  bool updateShouldNotify(AppServices old) =>
      facilityRepository != old.facilityRepository ||
      locationService != old.locationService ||
      uriLauncher != old.uriLauncher ||
      assessmentRepository != old.assessmentRepository ||
      addressLookup != old.addressLookup;
}

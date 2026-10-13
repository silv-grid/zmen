import 'package:flutter/widgets.dart';

import '../../data/repositories/overpass_facility_repository.dart';
import '../../data/services/geolocator_location_service.dart';
import '../../features/doctor/domain/facility_repository.dart';
import '../../features/doctor/domain/location_service.dart';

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
    required super.child,
  });

  /// The production implementations: live Overpass and the device's GPS.
  /// The only place the app picks them; `ZmenApp` calls each once.
  static FacilityRepository createRealFacilityRepository() =>
      OverpassFacilityRepository();
  static LocationService createRealLocationService() =>
      GeolocatorLocationService();

  final FacilityRepository facilityRepository;
  final LocationService locationService;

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
      locationService != old.locationService;
}

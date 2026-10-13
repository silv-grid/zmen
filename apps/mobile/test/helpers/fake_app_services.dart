import 'package:flutter/widgets.dart';
import 'package:zmen_mobile/core/services/app_services.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/location_service.dart';

/// Wraps [child] in an [AppServices] backed by fakes, so no test reaches the
/// network or the GPS. Pass your own fakes to assert on them.
Widget withFakeServices(
  Widget child, {
  FacilityRepository? repository,
  LocationService? location,
}) => AppServices(
  facilityRepository: repository ?? FakeFacilityRepository(),
  locationService: location ?? FakeLocationService(),
  child: child,
);

/// For `MaterialApp(builder: fakeServicesBuilder)`: provides fakes above the
/// navigator, so pushed routes see them too.
Widget fakeServicesBuilder(BuildContext context, Widget? child) =>
    withFakeServices(child ?? const SizedBox.shrink());

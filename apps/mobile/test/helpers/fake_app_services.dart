import 'package:flutter/widgets.dart';
import 'package:zmen_mobile/core/services/app_services.dart';
import 'package:zmen_mobile/core/services/facility_actions.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/location_service.dart';

/// Records the URIs the app tries to open instead of launching them.
/// [result] is what the launch reports; [throwOnLaunch] simulates a platform
/// error.
class RecordingUriLauncher {
  RecordingUriLauncher({this.result = true, this.throwOnLaunch = false});

  bool result;
  bool throwOnLaunch;
  final List<Uri> launched = [];

  Future<bool> call(Uri uri) async {
    launched.add(uri);
    if (throwOnLaunch) throw StateError('no handler');
    return result;
  }
}

/// Wraps [child] in an [AppServices] backed by fakes, so no test reaches the
/// network or the GPS. Pass your own fakes to assert on them.
Widget withFakeServices(
  Widget child, {
  FacilityRepository? repository,
  LocationService? location,
  UriLauncher? uriLauncher,
}) => AppServices(
  facilityRepository: repository ?? FakeFacilityRepository(),
  locationService: location ?? FakeLocationService(),
  uriLauncher: uriLauncher ?? RecordingUriLauncher().call,
  child: child,
);

/// For `MaterialApp(builder: fakeServicesBuilder)`: provides fakes above the
/// navigator, so pushed routes see them too.
Widget fakeServicesBuilder(BuildContext context, Widget? child) =>
    withFakeServices(child ?? const SizedBox.shrink());

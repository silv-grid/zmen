import 'package:flutter/widgets.dart';
import 'package:zmen_mobile/core/services/app_services.dart';
import 'package:zmen_mobile/core/services/facility_actions.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/data/repositories/fake_address_lookup.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/repositories/pro_assessment_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/location_service.dart';
import 'package:zmen_mobile/features/profile/domain/address_lookup.dart';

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

/// An in-memory [ProAssessmentRepository]: no Firebase. [assessments] are the
/// `pro_assessments` documents by id, [history] the timeline. [save] records
/// its arguments in [saved], or throws [saveError] when set.
class FakeProAssessmentRepository implements ProAssessmentRepository {
  FakeProAssessmentRepository({
    Map<String, Map<String, dynamic>>? assessments,
    List<HistoryEntry>? history,
    this.saveError,
  }) : assessments = assessments ?? {},
       history = history ?? [];

  final Map<String, Map<String, dynamic>> assessments;
  final List<HistoryEntry> history;
  Object? saveError;
  final List<Map<String, dynamic>> saved = [];

  @override
  Future<void> save({
    required String classificationResult,
    required double phLevel,
    required double spermConcentration,
    required double? viscosity,
    required int abnormalCount,
    required List<String> abnormalParameters,
  }) async {
    final error = saveError;
    if (error != null) throw error;
    saved.add({
      'classificationResult': classificationResult,
      'phLevel': phLevel,
      'spermConcentration': spermConcentration,
      'viscosity': viscosity,
      'abnormalCount': abnormalCount,
      'abnormalParameters': abnormalParameters,
    });
  }

  @override
  Stream<List<HistoryEntry>> watchHistory({int limit = 20}) =>
      Stream.value(history.take(limit).toList());

  @override
  Future<Map<String, dynamic>?> getAssessment(String id) async =>
      assessments[id];

  @override
  Future<HistoryEntry> withMetrics(HistoryEntry entry) async {
    if (entry.hasMetrics) return entry;
    return entry.mergeAssessment(await getAssessment(entry.sourceId));
  }
}

/// Wraps [child] in an [AppServices] backed by fakes, so no test reaches the
/// network or the GPS. Pass your own fakes to assert on them.
Widget withFakeServices(
  Widget child, {
  FacilityRepository? repository,
  LocationService? location,
  UriLauncher? uriLauncher,
  ProAssessmentRepository? assessments,
  AddressLookup? addressLookup,
}) => AppServices(
  facilityRepository: repository ?? FakeFacilityRepository(),
  locationService: location ?? FakeLocationService(),
  uriLauncher: uriLauncher ?? RecordingUriLauncher().call,
  assessmentRepository: assessments ?? FakeProAssessmentRepository(),
  // Finds nothing by default, so a granted fake location never pre-fills a
  // profile address in a test that is not about it.
  addressLookup:
      addressLookup ??
      FakeAddressLookup(const AddressUnavailable(AddressFailure.noResult)),
  child: child,
);

/// For `MaterialApp(builder: fakeServicesBuilder)`: provides fakes above the
/// navigator, so pushed routes see them too.
Widget fakeServicesBuilder(BuildContext context, Widget? child) =>
    withFakeServices(child ?? const SizedBox.shrink());

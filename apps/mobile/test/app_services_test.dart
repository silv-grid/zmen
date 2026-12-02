import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/services/app_services.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/repositories/overpass_facility_repository.dart';
import 'package:zmen_mobile/data/repositories/pro_assessment_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/data/services/geolocator_location_service.dart';

import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'helpers/fake_app_services.dart';

void main() {
  group('production defaults', () {
    test('the real factories build Overpass and the geolocator', () {
      expect(
        AppServices.createRealFacilityRepository(),
        isA<OverpassFacilityRepository>(),
      );
      expect(
        AppServices.createRealLocationService(),
        isA<GeolocatorLocationService>(),
      );
      expect(
        AppServices.createRealAssessmentRepository(),
        isA<ProAssessmentRepository>(),
      );
    });

    test('nothing in lib/ outside lib/data/ constructs a fake', () {
      final offenders = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        if (entity.path.startsWith('lib/data/')) continue;
        final text = entity.readAsStringSync();
        if (text.contains('FakeFacilityRepository') ||
            text.contains('FakeLocationService') ||
            text.contains('FakeProAssessmentRepository')) {
          offenders.add(entity.path);
        }
      }
      expect(offenders, isEmpty);
    });
  });

  group('AppServices lookup', () {
    testWidgets('a page without an ancestor fails instead of using a fake', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const FindHospitalPage()),
      );
      expect(tester.takeException(), isAssertionError);
    });

    testWidgets('a page uses the provided services', (tester) async {
      final repo = FakeFacilityRepository.empty();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: withFakeServices(
            const FindHospitalPage(),
            repository: repo,
            location: FakeLocationService(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.callCount, 1);
    });
  });
}

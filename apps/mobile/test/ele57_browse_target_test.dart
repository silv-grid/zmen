import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/domain/location_service.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/fake_app_services.dart';
import 'helpers/sdk_fonts.dart';
import 'helpers/stub_tile_provider.dart';

/// ELE-57 QA gap: Find a Hospital's browse mode (the "Search this area" pill)
/// is a 48 px tap target with a label at text scale 1.0 and 1.3, on both sizes.

const _sizes = <Size>[Size(360, 640), Size(412, 915)];
const _scales = <double>[1.0, 1.3];

const _nearby = <Facility>[
  Facility(
    id: 'node/1',
    name: 'Alpha Family Doctor',
    type: FacilityType.doctor,
    specialties: {Specialty.general},
    lat: 14.5997,
    lon: 120.9845,
    distanceKm: 0,
    phone: '+63 2 8000 0001',
  ),
];

void main() {
  setUpAll(() async {
    await loadBundledFonts();
    await loadSdkFonts();
  });

  for (final size in _sizes) {
    for (final scale in _scales) {
      final where = '${size.width.toInt()}x${size.height.toInt()} @ $scale';

      testWidgets('browse mode: Search this area is a 48 px target ($where)', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(() {
          tester.view.reset();
          tester.platformDispatcher.clearAllTestValues();
        });
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            builder: fakeServicesBuilder,
            home: FindHospitalPage(
              facilityRepository: FakeFacilityRepository(facilities: _nearby),
              locationService: FakeLocationService(
                status: LocationStatus.denied,
              ),
              tileProvider: StubTileProvider(),
            ),
          ),
        );
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }
        await tester.tap(find.text('Browse the map instead'));
        for (var i = 0; i < 3; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        final pill = find.byKey(const Key('search-this-area'));
        expect(pill, findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(tester.getSize(pill).height, greaterThanOrEqualTo(48));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    }
  }
}

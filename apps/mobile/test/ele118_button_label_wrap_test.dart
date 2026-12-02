import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/effective_text_size.dart';
import 'helpers/stub_tile_provider.dart';

/// ELE-118: the facility card's Call and Directions labels never break inside
/// a word, are never cut off, and are never drawn smaller than the 14 px the
/// default user sees at 393. When both do not fit side by side the buttons
/// stack instead.
const _buttonSize = 14.0;

void _view(WidgetTester tester, double w, double h) {
  tester.view.physicalSize = Size(w, h);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Widget _app(double scale, Widget body) => MaterialApp(
  theme: AppTheme.light,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: body,
);

Widget _card() => Scaffold(
  body: Padding(
    padding: const EdgeInsets.all(16),
    child: HospitalCard(
      name: 'Hospital',
      distanceLabel: '1.2 km',
      categoryLabel: 'Hospital',
      typeIcon: Icons.local_hospital_outlined,
      phone: '+10000000',
      onCall: () {},
      onDirections: () {},
    ),
  ),
);

Widget _page(double scale) => _app(
  scale,
  FindHospitalPage(
    facilityRepository: FakeFacilityRepository(
      facilities: const [
        Facility(
          id: 'node/1',
          name: 'Alpha General Hospital',
          type: FacilityType.hospital,
          specialties: {Specialty.general},
          lat: 14.5896,
          lon: 120.9611,
          distanceKm: 0,
          phone: '+63 2 8000 0001',
        ),
      ],
    ),
    locationService: FakeLocationService(),
    tileProvider: StubTileProvider(),
  ),
);

void _expectReadable(WidgetTester tester, double scale) {
  for (final label in ['Call', 'Directions']) {
    final f = find.text(label);
    expect(f, findsOneWidget);
    expect(wordsAreWhole(tester, f), isTrue, reason: '$label broken or cut');
    final size = effectiveTextSize(
      tester,
      f,
      baseSize: _buttonSize,
      scale: scale,
    );
    // ignore: avoid_print
    print('ELE118 $label scale $scale effective $size px');
    expect(size, greaterThanOrEqualTo(_buttonSize * scale - 0.01));
  }
}

void main() {
  setUpAll(loadBundledFonts);

  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('card $width x$scale: labels whole and full size', (
        tester,
      ) async {
        _view(tester, width, 700);
        await tester.pumpWidget(_app(scale, _card()));
        _expectReadable(tester, scale);
      });

      testWidgets('page $width x$scale: labels whole and full size', (
        tester,
      ) async {
        _view(tester, width, 2400);
        await tester.pumpWidget(_page(scale));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        _expectReadable(tester, scale);
      });
    }
  }

  testWidgets('page 393 x1.0: Call and Directions sit side by side', (
    tester,
  ) async {
    _view(tester, 393, 2400);
    await tester.pumpWidget(_page(1.0));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final call = tester.getRect(find.byType(FilledButton).first);
    final dirs = tester.getRect(find.byType(FilledButton).last);
    expect(call.top, dirs.top);
    expect(call.height, 52);
    expect(dirs.height, 52);
    expect(call.right, lessThan(dirs.left));
  });

  testWidgets('card 320 x1.5: buttons stack, each full width', (tester) async {
    _view(tester, 320, 700);
    await tester.pumpWidget(_app(1.5, _card()));
    final call = tester.getRect(find.byType(FilledButton).first);
    final dirs = tester.getRect(find.byType(FilledButton).last);
    expect(call.bottom, lessThanOrEqualTo(dirs.top));
    expect(call.width, dirs.width);
    expect(dirs.right, lessThanOrEqualTo(320));
  });

  testWidgets('card without a phone: Directions alone, full width', (
    tester,
  ) async {
    _view(tester, 320, 700);
    await tester.pumpWidget(
      _app(
        1.5,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: HospitalCard(
              name: 'Hospital',
              distanceLabel: '1.2 km',
              categoryLabel: 'Hospital',
              typeIcon: Icons.local_hospital_outlined,
              onDirections: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.text('Call'), findsNothing);
    expect(wordsAreWhole(tester, find.text('Directions')), isTrue);
  });
}

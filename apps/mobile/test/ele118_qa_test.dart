import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/effective_scale.dart';
import 'helpers/stub_tile_provider.dart';
import 'helpers/text_lines.dart';

/// ELE-118 (QA): single-word pill labels scale down instead of breaking, but
/// only when they must; multi-word labels still wrap; 393 x 1.0 is untouched.
const _buttonSize = 14.0;

Future<void> _size(WidgetTester tester, double w, double h) async {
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

int _lines(WidgetTester tester, Finder f) =>
    lineCount(tester.renderObject<RenderParagraph>(f));

void main() {
  setUpAll(loadBundledFonts);

  group('HospitalCard', () {
    for (final scale in [1.0, 1.5]) {
      testWidgets('320 x$scale: one line each, Directions is not below 14 px '
          'at large text', (tester) async {
        await _size(tester, 320, 700);
        await tester.pumpWidget(_app(scale, _card()));
        for (final label in ['Call', 'Directions']) {
          expect(_lines(tester, find.text(label)), 1, reason: label);
        }
        final size = effectiveSize(
          tester,
          find.text('Directions'),
          baseSize: _buttonSize,
          scale: scale,
        );
        if (scale > 1) {
          // The large-text user must not see smaller text than the default
          // user at 393 (14 px).
          expect(size, greaterThanOrEqualTo(_buttonSize));
        }
      });
    }

    testWidgets('393 x1.0: Call and Directions at their natural 14 px', (
      tester,
    ) async {
      await _size(tester, 393, 852);
      await tester.pumpWidget(_app(1.0, _card()));
      for (final label in ['Call', 'Directions']) {
        expect(fitRatio(tester, find.text(label)), closeTo(1, 0.001));
      }
      expect(tester.getSize(find.byType(FilledButton).first).height, 52);
      expect(tester.getSize(find.byType(FilledButton).last).height, 52);
    });

    // The Lead replaced "always the same row" with "same row only while both
    // labels fit at natural size, otherwise Call stacks above Directions".
    testWidgets('320 x1.5: buttons stack, Call above Directions, full width', (
      tester,
    ) async {
      await _size(tester, 320, 700);
      await tester.pumpWidget(_app(1.5, _card()));
      final call = tester.getRect(find.byType(FilledButton).first);
      final dirs = tester.getRect(find.byType(FilledButton).last);
      final card = tester.getRect(find.byType(HospitalCard));
      expect(call.bottom, lessThanOrEqualTo(dirs.top));
      expect(call.width, dirs.width);
      expect(call.left, dirs.left);
      expect(call.left, greaterThanOrEqualTo(card.left));
      expect(call.right, lessThanOrEqualTo(card.right));
    });

    testWidgets('393 x1.0: buttons share one row, equal size', (tester) async {
      await _size(tester, 393, 852);
      await tester.pumpWidget(_app(1.0, _card()));
      final call = tester.getRect(find.byType(FilledButton).first);
      final dirs = tester.getRect(find.byType(FilledButton).last);
      expect(call.top, dirs.top);
      expect(call.height, dirs.height);
      expect(call.width, closeTo(dirs.width, 0.5));
      expect(call.right, lessThan(dirs.left));
    });

    testWidgets('no phone: a single full-width Directions at 320 x1.5', (
      tester,
    ) async {
      await _size(tester, 320, 700);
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
      expect(find.byType(FilledButton), findsOneWidget);
      final card = tester.getRect(find.byType(HospitalCard));
      final btn = tester.getRect(find.byType(FilledButton));
      expect(btn.right, lessThanOrEqualTo(card.right));
      expect(_lines(tester, find.text('Directions')), 1);
    });
  });

  group('Find a Hospital page facility card', () {
    const facilities = [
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
    ];

    for (final scale in [1.0, 1.5]) {
      testWidgets(
        '320 x$scale: one line, large-text Directions not below 14 px',
        (tester) async {
          await _size(tester, 320, 2400);
          await tester.pumpWidget(
            _app(
              scale,
              FindHospitalPage(
                facilityRepository: FakeFacilityRepository(
                  facilities: facilities,
                ),
                locationService: FakeLocationService(),
                tileProvider: StubTileProvider(),
              ),
            ),
          );
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
          final dirs = find.text('Directions');
          expect(dirs, findsOneWidget);
          expect(_lines(tester, dirs), 1);
          expect(_lines(tester, find.text('Call')), 1);
          final size = effectiveSize(
            tester,
            dirs,
            baseSize: _buttonSize,
            scale: scale,
          );
          // ignore: avoid_print
          print('QA118 page 320 x$scale Directions effective $size px');
          if (scale > 1) expect(size, greaterThanOrEqualTo(_buttonSize));
        },
      );
    }
  });

  group('HospitalCard layout choice (re-verification)', () {
    for (final (w, scale) in [(320.0, 1.0), (320.0, 1.5), (393.0, 1.5)]) {
      testWidgets('$w x$scale: whole words, inside the card, no overlap', (
        tester,
      ) async {
        await _size(tester, w, 700);
        await tester.pumpWidget(_app(scale, _card()));
        expect(tester.takeException(), isNull);
        final card = tester.getRect(find.byType(HospitalCard));
        final btns = [
          for (final f in tester.widgetList(find.byType(FilledButton)))
            tester.getRect(find.byWidget(f)),
        ];
        expect(btns, hasLength(2));
        expect(btns[0].overlaps(btns[1]), isFalse);
        for (final b in btns) {
          expect(b.left, greaterThanOrEqualTo(card.left));
          expect(b.right, lessThanOrEqualTo(card.right));
          expect(b.height, greaterThanOrEqualTo(52));
        }
        for (final label in ['Call', 'Directions']) {
          final p = tester.renderObject<RenderParagraph>(find.text(label));
          expect(wordsAreWhole(p), isTrue, reason: label);
          expect(fitRatio(tester, find.text(label)), closeTo(1, 0.001));
        }
      });
    }
  });

  group('other PillButton uses', () {
    // Single-word labels that exist in the app, with the width of a screen
    // button (393 less 20 px of page padding on each side).
    for (final label in ['Retry', 'Continue', 'Capture', 'Gallery', 'Return']) {
      testWidgets('"$label" is unscaled at 393 x1.0', (tester) async {
        await _size(tester, 393, 852);
        await tester.pumpWidget(
          _app(
            1.0,
            Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    PrimaryButton(label: label, onPressed: () {}),
                    TonalButton(label: label, onPressed: () {}),
                    DangerTonalButton(label: label, onPressed: () {}),
                  ],
                ),
              ),
            ),
          ),
        );
        for (final t in tester.widgetList<Text>(find.text(label))) {
          expect(t.style!.fontSize, _buttonSize);
        }
        for (var i = 0; i < 3; i++) {
          expect(fitRatio(tester, find.text(label).at(i)), closeTo(1, 0.001));
        }
        for (final b in tester.widgetList<FilledButton>(
          find.byType(FilledButton),
        )) {
          expect(tester.getSize(find.byWidget(b)).height, 52);
        }
      });
    }

    testWidgets('"Retry" with expand: false stays unscaled at 320 x1.0', (
      tester,
    ) async {
      await _size(tester, 320, 700);
      await tester.pumpWidget(
        _app(
          1.0,
          Scaffold(
            body: Center(
              child: TonalButton(
                label: 'Retry',
                onPressed: () {},
                expand: false,
              ),
            ),
          ),
        ),
      );
      expect(fitRatio(tester, find.text('Retry')), closeTo(1, 0.001));
    });

    testWidgets(
      'multi-word label wraps to two lines at 320 x1.5, no FittedBox',
      (tester) async {
        await _size(tester, 320, 700);
        await tester.pumpWidget(
          _app(
            1.5,
            Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(20),
                child: PrimaryButton(
                  label: 'Find Nearby Urologists & Clinics',
                  onPressed: () {},
                ),
              ),
            ),
          ),
        );
        final label = find.text('Find Nearby Urologists & Clinics');
        expect(_lines(tester, label), 2);
        expect(
          find.ancestor(of: label, matching: find.byType(FittedBox)),
          findsNothing,
        );
        expect(
          tester.renderObject<RenderParagraph>(label).size.width,
          lessThanOrEqualTo(320),
        );
      },
    );

    testWidgets('multi-word label stays on one line at 393 x1.0', (
      tester,
    ) async {
      await _size(tester, 393, 852);
      await tester.pumpWidget(
        _app(
          1.0,
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: PrimaryButton(label: 'Save Changes', onPressed: () {}),
            ),
          ),
        ),
      );
      expect(_lines(tester, find.text('Save Changes')), 1);
      expect(tester.getSize(find.byType(FilledButton)).height, 52);
    });
  });
}

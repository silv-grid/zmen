import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/services/facility_actions.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';

import 'helpers/fake_app_services.dart';
import 'helpers/stub_tile_provider.dart';

Facility _f({
  String name = 'Clinic',
  double lat = 14.5,
  double lon = 120.9,
  String? phone,
  FacilityType type = FacilityType.clinic,
}) => Facility(
  id: 'node/9',
  name: name,
  type: type,
  specialties: const {Specialty.general},
  lat: lat,
  lon: lon,
  distanceKm: 0,
  phone: phone,
);

Future<void> _pump(
  WidgetTester tester,
  Widget home,
  UriLauncher launcher,
) async {
  tester.view.physicalSize = const Size(393, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => withFakeServices(
        child ?? const SizedBox.shrink(),
        uriLauncher: launcher,
      ),
      home: home,
    ),
  );
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}

Widget _findHospital(List<Facility> all) => FindHospitalPage(
  facilityRepository: FakeFacilityRepository(facilities: all),
  locationService: FakeLocationService(),
  tileProvider: StubTileProvider(),
);

Finder _in(String key, String text) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.text(text));

void main() {
  group('telUri formatting', () {
    test('a single number with separators and a leading + is cleaned', () {
      expect(telUri('+63-2-8123-4567').toString(), 'tel:+63281234567');
      expect(telUri(' (02) 8123 4567 ').toString(), 'tel:0281234567');
    });

    test('whitespace-only and symbol-only input is null', () {
      expect(telUri('   '), isNull);
      expect(telUri('-()/ .'), isNull);
    });

    test('non-ASCII digits are dropped', () {
      expect(telUri('٠٩١٧'), isNull);
    });

    test('the scheme is tel and the URI has no query or authority', () {
      final u = telUri('+63 2 8123 4567')!;
      expect(u.scheme, 'tel');
      expect(u.hasQuery, isFalse);
      expect(u.hasAuthority, isFalse);
    });
  });

  group('geoUri formatting', () {
    test('negative coordinates keep their sign and use a dot', () {
      expect(
        geoUri(_f(name: 'A', lat: -33.8688, lon: -151.2093)).toString(),
        'geo:0,0?q=-33.8688,-151.2093(A)',
      );
    });

    test('full double precision is kept', () {
      expect(
        geoUri(
          _f(name: 'A', lat: 14.123456789012, lon: 120.987654321098),
        ).toString(),
        'geo:0,0?q=14.123456789012,120.987654321098(A)',
      );
    });

    test('Philippine-range coordinates never use exponent notation', () {
      final s = geoUri(_f(name: 'A', lat: 5.0, lon: 116.0)).toString();
      expect(RegExp(r'\de-?\d').hasMatch(s), isFalse);
    });

    test('quotes, percent, hash and plus are encoded in the label', () {
      expect(
        geoUri(
          _f(name: 'St. Luke\'s "Main" 100% #1 +x', lat: 1, lon: 2),
        ).toString(),
        'geo:0,0?q=1.0,2.0'
        '(St.%20Luke\'s%20%22Main%22%20100%25%20%231%20%2Bx)',
      );
    });

    test('an unbalanced parenthesis cannot close the label early', () {
      final s = geoUri(_f(name: 'A)B(C', lat: 1, lon: 2)).toString();
      expect(s, 'geo:0,0?q=1.0,2.0(A%29B%28C)');
      expect(RegExp(r'\)').allMatches(s), hasLength(1));
    });

    test('the label round-trips through percent-decoding', () {
      const name = 'Dr. Reyes & Sons (Ünit 2) 日本';
      final s = geoUri(_f(name: name)).toString();
      final label = s.substring(s.indexOf('(') + 1, s.length - 1);
      expect(Uri.decodeComponent(label), name);
    });

    test('the geo URI keeps the geo scheme and has no tel parts', () {
      final u = geoUri(_f());
      expect(u.scheme, 'geo');
      expect(u.toString(), startsWith('geo:0,0?q='));
    });
  });

  group('launch behavior', () {
    testWidgets(
      'a launch that completes after the page is gone does not throw',
      (tester) async {
        final pending = Completer<bool>();
        Future<bool> launcher(Uri _) => pending.future;
        late BuildContext homeContext;
        await _pump(
          tester,
          Builder(
            builder: (context) {
              homeContext = context;
              return const Scaffold(body: Text('home'));
            },
          ),
          launcher,
        );
        Navigator.of(homeContext).push(
          MaterialPageRoute<void>(
            builder: (_) => _findHospital([_f(phone: '+63 2 8123 4567')]),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(_in('facility-card-node/9', 'Directions'));
        await tester.pump();
        Navigator.of(homeContext).pop();
        await tester.pumpAndSettle();
        pending.complete(false);
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('a second failure replaces the first SnackBar', (tester) async {
      final launcher = RecordingUriLauncher(result: false);
      await _pump(
        tester,
        _findHospital([_f(phone: '+63 2 8123 4567')]),
        launcher.call,
      );
      await tester.tap(_in('facility-card-node/9', 'Call'));
      await tester.pump();
      expect(find.text("Couldn't open the phone dialer."), findsOneWidget);
      await tester.tap(_in('facility-card-node/9', 'Directions'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text("Couldn't open maps."), findsOneWidget);
      expect(find.text("Couldn't open the phone dialer."), findsNothing);
      expect(launcher.launched, hasLength(2));
    });

    testWidgets('Directions sends the geo URI and never a tel URI', (
      tester,
    ) async {
      final launcher = RecordingUriLauncher();
      await _pump(
        tester,
        _findHospital([_f(name: 'Beta', phone: '+63 2 8123 4567')]),
        launcher.call,
      );
      await tester.tap(_in('facility-card-node/9', 'Directions'));
      await tester.pump();
      expect(launcher.launched.single.scheme, 'geo');
      expect(launcher.launched.single.toString(), contains('(Beta)'));
    });

    testWidgets('an onCall override bypasses the launcher', (tester) async {
      final launcher = RecordingUriLauncher();
      final called = <String>[];
      await _pump(
        tester,
        FindHospitalPage(
          facilityRepository: FakeFacilityRepository(
            facilities: [_f(phone: '+63 2 8123 4567')],
          ),
          locationService: FakeLocationService(),
          tileProvider: StubTileProvider(),
          onCall: (f) => called.add('call'),
          onDirections: (f) => called.add('dir'),
        ),
        launcher.call,
      );
      await tester.tap(_in('facility-card-node/9', 'Call'));
      await tester.pump();
      await tester.tap(_in('facility-card-node/9', 'Directions'));
      await tester.pump();
      expect(called, ['call', 'dir']);
      expect(launcher.launched, isEmpty);
    });

    testWidgets('a doctor without a phone shows no Call', (tester) async {
      final launcher = RecordingUriLauncher();
      await _pump(
        tester,
        FindHospitalPage(
          facilityRepository: FakeFacilityRepository(
            facilities: [_f(type: FacilityType.doctor)],
          ),
          locationService: FakeLocationService(),
          tileProvider: StubTileProvider(),
        ),
        launcher.call,
      );
      expect(_in('facility-card-node/9', 'Call'), findsNothing);
      expect(launcher.launched, isEmpty);
    });

    testWidgets('a successful launch shows no SnackBar', (tester) async {
      final launcher = RecordingUriLauncher();
      await _pump(
        tester,
        _findHospital([_f(phone: '+63 2 8123 4567')]),
        launcher.call,
      );
      await tester.tap(_in('facility-card-node/9', 'Call'));
      await tester.pump();
      await tester.tap(_in('facility-card-node/9', 'Directions'));
      await tester.pump();
      expect(find.byType(SnackBar), findsNothing);
    });
  });
}

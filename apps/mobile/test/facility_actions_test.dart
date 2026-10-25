import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/router/main_shell.dart';
import 'package:zmen_mobile/core/services/facility_actions.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/presentation/call_doctor_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';

import 'helpers/fake_app_services.dart';
import 'helpers/stub_tile_provider.dart';

const _alpha = Facility(
  id: 'node/1',
  name: 'Alpha General Hospital',
  type: FacilityType.hospital,
  specialties: {Specialty.general},
  lat: 14.5896,
  lon: 120.9611,
  distanceKm: 0,
  phone: '+63 (2) 8000-0001',
  address: '1 Alpha Street, Manila',
);
const _doctor = Facility(
  id: 'node/2',
  name: 'Dr. Reyes & Sons (Ünit 2)',
  type: FacilityType.doctor,
  specialties: {Specialty.urology},
  lat: 14.6094,
  lon: 121.0073,
  distanceKm: 0,
  phone: '0917 123 4567',
);
const _junkPhone = Facility(
  id: 'node/3',
  name: 'Junk Phone Doctor',
  type: FacilityType.doctor,
  specialties: {Specialty.general},
  lat: 14.6000,
  lon: 120.9850,
  distanceKm: 0,
  phone: 'n/a',
);
const _noPhone = Facility(
  id: 'node/4',
  name: 'No Phone Clinic',
  type: FacilityType.clinic,
  specialties: {Specialty.general},
  lat: 14.6094,
  lon: 120.9611,
  distanceKm: 0,
);

Widget _app(Widget home, RecordingUriLauncher launcher) => MaterialApp(
  theme: AppTheme.light,
  builder: (context, child) => withFakeServices(
    child ?? const SizedBox.shrink(),
    uriLauncher: launcher.call,
  ),
  home: home,
);

Future<void> _pumpApp(
  WidgetTester tester,
  Widget home,
  RecordingUriLauncher launcher,
) async {
  tester.view.physicalSize = const Size(393, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(home, launcher));
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}

FakeFacilityRepository _repo(List<Facility> all) =>
    FakeFacilityRepository(facilities: all);

Widget _findHospital(List<Facility> all) => FindHospitalPage(
  facilityRepository: _repo(all),
  locationService: FakeLocationService(),
  tileProvider: StubTileProvider(),
);

Widget _callDoctor(List<Facility> all) => CallDoctorPage(
  facilityRepository: _repo(all),
  locationService: FakeLocationService(),
  tileProvider: StubTileProvider(),
);

Finder _in(String key, String text) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.text(text));

Finder _inSheet(String text) => find.descendant(
  of: find.byType(HospitalDetailsSheet),
  matching: find.text(text),
);

const _geoAlpha = 'geo:0,0?q=14.5896,120.9611(Alpha%20General%20Hospital)';

void main() {
  group('URI builders', () {
    test('telUri keeps digits and +, drops the rest', () {
      expect(telUri('+63 (2) 8000-0001').toString(), 'tel:+63280000001');
      expect(telUri('0917 123 4567').toString(), 'tel:09171234567');
    });

    test('telUri is null for null, empty and junk', () {
      expect(telUri(null), isNull);
      expect(telUri(''), isNull);
      expect(telUri('n/a'), isNull);
    });

    test('geoUri labels a plain name', () {
      expect(geoUri(_alpha).toString(), _geoAlpha);
    });

    test('geoUri encodes &, parentheses, spaces and non-ASCII letters', () {
      expect(
        geoUri(_doctor).toString(),
        'geo:0,0?q=14.6094,121.0073'
        '(Dr.%20Reyes%20%26%20Sons%20%28%C3%9Cnit%202%29)',
      );
    });
  });

  group('Find a Hospital', () {
    testWidgets('list Call and Directions launch tel: and geo:', (
      tester,
    ) async {
      final launcher = RecordingUriLauncher();
      await _pumpApp(tester, _findHospital([_alpha]), launcher);
      await tester.tap(_in('facility-card-node/1', 'Call'));
      await tester.pump();
      await tester.tap(_in('facility-card-node/1', 'Directions'));
      await tester.pump();
      expect(launcher.launched.map((u) => u.toString()), [
        'tel:+63280000001',
        _geoAlpha,
      ]);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('map sheet Call and Directions launch tel: and geo:', (
      tester,
    ) async {
      final launcher = RecordingUriLauncher();
      await _pumpApp(tester, _findHospital([_alpha]), launcher);
      await tester.tap(find.byKey(const Key('facility-marker-node/1')));
      await tester.pumpAndSettle();
      await tester.tap(_inSheet('Call'));
      await tester.pump();
      await tester.tap(_inSheet('Directions'));
      await tester.pump();
      expect(launcher.launched.map((u) => u.toString()), [
        'tel:+63280000001',
        _geoAlpha,
      ]);
    });

    testWidgets('a facility without a phone has no Call and still routes', (
      tester,
    ) async {
      final launcher = RecordingUriLauncher();
      await _pumpApp(tester, _findHospital([_noPhone]), launcher);
      expect(_in('facility-card-node/4', 'Call'), findsNothing);
      await tester.tap(_in('facility-card-node/4', 'Directions'));
      await tester.pump();
      expect(launcher.launched, hasLength(1));
      expect(launcher.launched.single.scheme, 'geo');
    });

    testWidgets('Directions shows a notice when nothing opens it', (
      tester,
    ) async {
      final launcher = RecordingUriLauncher(result: false);
      await _pumpApp(tester, _findHospital([_alpha]), launcher);
      await tester.tap(_in('facility-card-node/1', 'Directions'));
      await tester.pump();
      expect(find.text("Couldn't open maps."), findsOneWidget);
      expect(find.byKey(const Key('app-notice-error')), findsOneWidget);
    });

    testWidgets('tapping Directions twice shows one notice', (tester) async {
      final launcher = RecordingUriLauncher(result: false);
      await _pumpApp(tester, _findHospital([_alpha]), launcher);
      await tester.tap(_in('facility-card-node/1', 'Directions'));
      await tester.pump();
      await tester.tap(_in('facility-card-node/1', 'Directions'));
      await tester.pump();
      expect(find.text("Couldn't open maps."), findsOneWidget);
    });

    testWidgets('Call shows a SnackBar when the launcher throws', (
      tester,
    ) async {
      final launcher = RecordingUriLauncher(throwOnLaunch: true);
      await _pumpApp(tester, _findHospital([_alpha]), launcher);
      await tester.tap(_in('facility-card-node/1', 'Call'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text("Couldn't open the phone dialer."), findsOneWidget);
    });

    testWidgets('the sheet Directions failure shows a SnackBar', (
      tester,
    ) async {
      final launcher = RecordingUriLauncher(throwOnLaunch: true);
      await _pumpApp(tester, _findHospital([_alpha]), launcher);
      await tester.tap(find.byKey(const Key('facility-marker-node/1')));
      await tester.pumpAndSettle();
      await tester.tap(_inSheet('Directions'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text("Couldn't open maps."), findsOneWidget);
    });
  });

  group('Call a Doctor', () {
    testWidgets('a doctor Call launches the cleaned tel: URI', (tester) async {
      final launcher = RecordingUriLauncher();
      await _pumpApp(tester, _callDoctor([_doctor]), launcher);
      await tester.tap(_in('doctor-row-node/2', 'Call'));
      await tester.pump();
      expect(launcher.launched.single.toString(), 'tel:09171234567');
    });

    testWidgets('the dialer button launches an empty tel:', (tester) async {
      final launcher = RecordingUriLauncher();
      await _pumpApp(tester, _callDoctor([_doctor]), launcher);
      await tester.tap(find.byKey(const Key('dialer-button')).first);
      await tester.pump();
      expect(launcher.launched.single.toString(), 'tel:');
    });

    testWidgets('a junk phone shows no Call and launches nothing', (
      tester,
    ) async {
      final launcher = RecordingUriLauncher();
      await _pumpApp(tester, _callDoctor([_junkPhone]), launcher);
      // ELE-82: Call is hidden when telUri(phone) is null, so there is
      // nothing to tap. The row itself must still render.
      expect(find.byKey(const Key('doctor-row-node/3')), findsOneWidget);
      expect(_in('doctor-row-node/3', 'Call'), findsNothing);
      expect(launcher.launched, isEmpty);
    });

    testWidgets('Call and the dialer show a SnackBar on false and on throw', (
      tester,
    ) async {
      final launcher = RecordingUriLauncher(result: false);
      await _pumpApp(tester, _callDoctor([_doctor]), launcher);
      await tester.tap(_in('doctor-row-node/2', 'Call'));
      await tester.pump();
      expect(find.text("Couldn't open the phone dialer."), findsOneWidget);

      launcher
        ..result = true
        ..throwOnLaunch = true;
      await tester.tap(find.byKey(const Key('dialer-button')).first);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text("Couldn't open the phone dialer."), findsOneWidget);
    });
  });

  testWidgets('inside MainShell the SnackBar shows on a failed Call', (
    tester,
  ) async {
    final launcher = RecordingUriLauncher(result: false);
    tester.view.physicalSize = const Size(393, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const MainShell(), launcher));
    await tester.pump();
    await tester.tap(find.text('Care').last);
    await tester.pumpAndSettle();
    final call = find.text('Call');
    expect(call, findsWidgets);
    await tester.tap(call.first);
    await tester.pump();
    expect(launcher.launched.single.scheme, 'tel');
    expect(find.text("Couldn't open the phone dialer."), findsOneWidget);
  });

  group('ELE-82 telUri dials the first number only', () {
    const cases = <String, String>{
      '+63 2 1234; +63 2 5678': 'tel:+6321234',
      '0917 123 4567 / 0918 765 4321': 'tel:09171234567',
      '0917 123 4567, 0918 765 4321': 'tel:09171234567',
      '(02) 8123-4567 ext. 12': 'tel:0281234567',
      '+63 2 8123 4567 ext12': 'tel:+63281234567',
      '0917 123 4567 X 12': 'tel:09171234567',
      '0917 123 4567 x12': 'tel:09171234567',
      '++63 2': 'tel:+632',
      '63+2': 'tel:632',
      'n/a; 0917 123 4567': 'tel:09171234567',
      '(02) 8123-4567': 'tel:0281234567',
      '+63 (2) 8000-0001': 'tel:+63280000001',
      '09171234567': 'tel:09171234567',
    };
    cases.forEach((input, expected) {
      test('"$input" -> $expected', () {
        expect(telUri(input).toString(), expected);
      });
    });

    test('null when nothing dialable is left', () {
      expect(telUri('n/a'), isNull);
      expect(telUri('ext 5'), isNull);
      expect(telUri(' ; / '), isNull);
    });
  });

  group('ELE-84 telUri keeps a + that comes before the first digit', () {
    const cases = <String, String>{
      '(+63) 2 8123 4567': 'tel:+63281234567',
      '( +63 ) 2 8123': 'tel:+6328123',
      '(02) 8123': 'tel:028123',
      'n/a +63 2 8123': 'tel:+6328123',
      '0917 123 4567; +63 2 8123': 'tel:09171234567',
      '63+2': 'tel:632',
      '++63 2': 'tel:+632',
    };
    cases.forEach((input, expected) {
      test('"$input" -> $expected', () {
        expect(telUri(input).toString(), expected);
      });
    });
  });
}

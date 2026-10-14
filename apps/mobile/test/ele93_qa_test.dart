import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/auth/presentation/login_page.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/location_service.dart';
import 'package:zmen_mobile/features/doctor/presentation/call_doctor_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/fetch_state_cards.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';
import 'package:zmen_mobile/features/doctor/presentation/location_gate.dart';

import 'helpers/stub_tile_provider.dart';

Future<void> _pumpButton(WidgetTester t, Widget button) => t.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: Center(child: button)),
  ),
);

SemanticsData _data(WidgetTester t, Finder f) =>
    t.getSemantics(f).getSemanticsData();

/// Semantics label of the one button under [scope] (a FilledButton's merged
/// node), plus its enabled flag.
SemanticsData _buttonData(WidgetTester t, Finder scope) =>
    _data(t, find.descendant(of: scope, matching: find.byType(PrimaryButton)));

class _FailThenSlow implements FacilityRepository {
  _FailThenSlow(this.slow);
  final Completer<List<Facility>> slow;
  int calls = 0;

  @override
  Future<List<Facility>> findNearby(FacilityQuery query) {
    calls++;
    if (calls == 1) {
      return Future.error(
        const FacilityException(FacilityErrorKind.network, 't'),
      );
    }
    return slow.future;
  }
}

class _RetryService extends FakeLocationService {
  final pending = Completer<LocationStatus>();
  int statusCalls = 0;

  @override
  Future<LocationStatus> status() {
    statusCalls++;
    if (statusCalls == 1) return Future.error(TimeoutException('first'));
    return pending.future;
  }
}

Finder _node(String variant) => variant == 'TonalButton'
    ? find.byType(TonalButton)
    : variant == 'DangerTonalButton'
    ? find.byType(DangerTonalButton)
    : find.byType(PrimaryButton);

void main() {
  group('ELE-93 every PillButton variant', () {
    final variants = <String, Widget Function(bool loading)>{
      'PrimaryButton': (l) =>
          PrimaryButton(label: 'Go', onPressed: () {}, loading: l),
      'PrimaryButton.outlined': (l) =>
          PrimaryButton.outlined(label: 'Go', onPressed: () {}, loading: l),
      'TonalButton': (l) =>
          TonalButton(label: 'Go', onPressed: () {}, loading: l),
      'DangerTonalButton': (l) =>
          DangerTonalButton(label: 'Go', onPressed: () {}, loading: l),
    };

    variants.forEach((name, build) {
      testWidgets('$name loading: "Go, loading", disabled, a button', (
        t,
      ) async {
        final h = t.ensureSemantics();
        await _pumpButton(t, build(true));
        final d = _data(t, _node(name));
        expect(d.label, 'Go, loading');
        expect(d.flagsCollection.isEnabled, Tristate.isFalse);
        expect(d.flagsCollection.isButton, isTrue);
        h.dispose();
      });

      testWidgets('$name idle: exactly "Go", enabled', (t) async {
        final h = t.ensureSemantics();
        await _pumpButton(t, build(false));
        final d = _data(t, _node(name));
        expect(d.label, 'Go');
        expect(d.flagsCollection.isEnabled, Tristate.isTrue);
        h.dispose();
      });
    });

    testWidgets('onPressed null (not loading) is disabled, no "loading"', (
      t,
    ) async {
      final h = t.ensureSemantics();
      await _pumpButton(t, const PrimaryButton(label: 'Go', onPressed: null));
      final d = _data(t, find.byType(PrimaryButton));
      expect(d.label, 'Go');
      expect(d.flagsCollection.isEnabled, Tristate.isFalse);
      h.dispose();
    });

    testWidgets('loading flips back to the plain label when done', (t) async {
      final h = t.ensureSemantics();
      await _pumpButton(
        t,
        PrimaryButton(label: 'Go', onPressed: () {}, loading: true),
      );
      expect(_data(t, find.byType(PrimaryButton)).label, 'Go, loading');
      await _pumpButton(t, PrimaryButton(label: 'Go', onPressed: () {}));
      expect(_data(t, find.byType(PrimaryButton)).label, 'Go');
      h.dispose();
    });

    testWidgets('no semantics node reads the label twice', (t) async {
      final h = t.ensureSemantics();
      await _pumpButton(
        t,
        PrimaryButton(label: 'Retry', onPressed: () {}, loading: true),
      );
      expect(find.bySemanticsLabel('Retry, loading'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Retry Retry')), findsNothing);
      expect(find.bySemanticsLabel(RegExp('loading.*loading')), findsNothing);
      h.dispose();
    });

    testWidgets('a long label keeps both the name and "loading"', (t) async {
      final h = t.ensureSemantics();
      await _pumpButton(
        t,
        SizedBox(
          width: 200,
          child: PrimaryButton(
            label: 'Find a hospital near me right now',
            onPressed: () {},
            loading: true,
          ),
        ),
      );
      expect(
        _data(t, find.byType(PrimaryButton)).label,
        'Find a hospital near me right now, loading',
      );
      h.dispose();
    });
  });

  group('ELE-93 no visual change', () {
    testWidgets('loading size is unchanged by the semantics wrapper', (
      t,
    ) async {
      await _pumpButton(
        t,
        PrimaryButton(label: 'Go', onPressed: () {}, loading: true),
      );
      final loading = t.getSize(find.byType(FilledButton));
      await _pumpButton(t, PrimaryButton(label: 'Go', onPressed: () {}));
      final idle = t.getSize(find.byType(FilledButton));
      expect(loading, idle);
      expect(loading.height, 52.0);
    });

    testWidgets('the semantics label is not painted as text', (t) async {
      await _pumpButton(
        t,
        PrimaryButton(label: 'Go', onPressed: () {}, loading: true),
      );
      expect(find.textContaining('loading'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });

  group('ELE-93 real screens', () {
    // LoginPage builds its own AuthRepository, so a sign-in cannot be held
    // open in a unit test; the busy label is covered by the PrimaryButton
    // tests above (Login passes `loading: _loading` to a PrimaryButton).
    testWidgets(
      'Login: label is plain "Log In" idle and again after a failure',
      (t) async {
        final h = t.ensureSemantics();
        await t.pumpWidget(
          MaterialApp(theme: AppTheme.light, home: const LoginPage()),
        );
        await t.pump();
        expect(find.bySemanticsLabel(RegExp('loading')), findsNothing);
        await t.tap(find.text('Log In'));
        await t.pumpAndSettle();
        expect(find.bySemanticsLabel(RegExp('loading')), findsNothing);
        expect(
          _data(t, find.widgetWithText(PrimaryButton, 'Log In')).label,
          'Log In',
        );
        h.dispose();
      },
    );

    testWidgets('FacilityErrorCard retrying: "Retry, loading"', (t) async {
      final h = t.ensureSemantics();
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: FacilityErrorCard(
              kind: FacilityErrorKind.network,
              onRetry: () {},
              retrying: true,
            ),
          ),
        ),
      );
      final d = _data(t, find.byType(PrimaryButton));
      expect(d.label, 'Retry, loading');
      expect(d.flagsCollection.isEnabled, Tristate.isFalse);
      expect(find.bySemanticsLabel(RegExp('Retry Retry')), findsNothing);
      h.dispose();
    });

    testWidgets('Call a Doctor busy Retry reads "Retry, loading"', (t) async {
      final h = t.ensureSemantics();
      final slow = Completer<List<Facility>>();
      t.view.physicalSize = const Size(393, 1400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CallDoctorPage(
            facilityRepository: _FailThenSlow(slow),
            locationService: FakeLocationService(),
            tileProvider: StubTileProvider(),
          ),
        ),
      );
      await t.pumpAndSettle();
      final card = find.byKey(const Key('facility-error-card'));
      expect(_buttonData(t, card).label, 'Retry');
      await t.tap(find.text('Retry'));
      await t.pump();
      final d = _buttonData(t, card);
      expect(d.label, 'Retry, loading');
      expect(d.flagsCollection.isEnabled, Tristate.isFalse);
      slow.complete(const []);
      await t.pumpAndSettle();
      h.dispose();
    });

    testWidgets('Find a Hospital busy Retry reads "Retry, loading"', (t) async {
      final h = t.ensureSemantics();
      final slow = Completer<List<Facility>>();
      t.view.physicalSize = const Size(393, 852);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: FindHospitalPage(
            facilityRepository: _FailThenSlow(slow),
            locationService: FakeLocationService(),
            tileProvider: StubTileProvider(),
          ),
        ),
      );
      await t.pumpAndSettle();
      final card = find.byKey(const Key('facility-error-card'));
      expect(_buttonData(t, card).label, 'Retry');
      await t.ensureVisible(find.text('Retry'));
      await t.pump();
      await t.tap(find.text('Retry'));
      await t.pump();
      final d = _buttonData(t, card);
      expect(d.label, 'Retry, loading');
      expect(d.flagsCollection.isEnabled, Tristate.isFalse);
      slow.complete(const []);
      await t.pumpAndSettle();
      h.dispose();
    });

    testWidgets('LocationGate busy Retry reads "Retry, loading"', (t) async {
      final h = t.ensureSemantics();
      final service = _RetryService();
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: LocationGate(
              service: service,
              grantedBuilder: (context, p) => const Text('granted'),
            ),
          ),
        ),
      );
      await t.pump();
      await t.pump();
      final panel = find.byKey(const Key('location-permission-panel'));
      expect(_buttonData(t, panel).label, 'Retry');
      await t.tap(find.text('Retry'));
      await t.pump();
      final d = _buttonData(t, panel);
      expect(d.label, 'Retry, loading');
      expect(d.flagsCollection.isEnabled, Tristate.isFalse);
      expect(find.bySemanticsLabel(RegExp('Retry Retry')), findsNothing);
      service.pending.complete(LocationStatus.granted);
      await t.pump();
      await t.pump();
      h.dispose();
    });
  });
}

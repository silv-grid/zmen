import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/location_service.dart';
import 'package:zmen_mobile/features/doctor/presentation/location_gate.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

Widget _gate(LocationService service, {VoidCallback? onBrowse}) => LocationGate(
  service: service,
  onBrowseWithoutLocation: onBrowse,
  grantedBuilder: (context, p) => Text('map ${p.lat},${p.lon}'),
);

/// Lets the gate's async status checks finish.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

void _lifecycle(WidgetTester tester, AppLifecycleState state) =>
    tester.binding.handleAppLifecycleStateChanged(state);

/// A service whose calls can be counted and made to throw.
class _CountingService extends FakeLocationService {
  _CountingService({super.status});

  int statusCalls = 0;
  Object? currentError;

  @override
  Future<LocationStatus> status() {
    statusCalls++;
    return super.status();
  }

  @override
  Future<LatLon> current() {
    final error = currentError;
    if (error != null) return Future.error(error);
    return super.current();
  }
}

void main() {
  group('LocationGate states', () {
    testWidgets('shows a skeleton, not a spinner, while checking', (
      tester,
    ) async {
      await tester.pumpWidget(_host(_gate(FakeLocationService())));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byKey(const Key('location-gate-loading')), findsOneWidget);
      await _settle(tester);
    });

    testWidgets('granted renders the map slot with the current position', (
      tester,
    ) async {
      await tester.pumpWidget(_host(_gate(FakeLocationService())));
      await _settle(tester);
      expect(find.text('map 14.5995,120.9842'), findsOneWidget);
      expect(find.byKey(const Key('location-permission-panel')), findsNothing);
    });

    testWidgets('denied shows Allow location', (tester) async {
      await tester.pumpWidget(
        _host(_gate(FakeLocationService(status: LocationStatus.denied))),
      );
      await _settle(tester);
      expect(
        find.byKey(const Key('location-permission-panel')),
        findsOneWidget,
      );
      expect(find.text('Allow location'), findsOneWidget);
      expect(find.text('Open app settings'), findsNothing);
      expect(find.text('Open location settings'), findsNothing);
    });

    testWidgets('deniedForever shows Open app settings', (tester) async {
      await tester.pumpWidget(
        _host(_gate(FakeLocationService(status: LocationStatus.deniedForever))),
      );
      await _settle(tester);
      expect(find.text('Open app settings'), findsOneWidget);
      expect(find.text('Allow location'), findsNothing);
    });

    testWidgets('servicesOff shows Open location settings', (tester) async {
      await tester.pumpWidget(
        _host(_gate(FakeLocationService(status: LocationStatus.servicesOff))),
      );
      await _settle(tester);
      expect(find.text('Open location settings'), findsOneWidget);
      expect(find.text('Allow location'), findsNothing);
    });

    testWidgets('the panel says location goes to OpenStreetMap', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(_gate(FakeLocationService(status: LocationStatus.denied))),
      );
      await _settle(tester);
      expect(find.textContaining('OpenStreetMap'), findsOneWidget);
    });
  });

  group('LocationPermissionPanel footer', () {
    /// The panel card's children: icon, title, body, primary button and the
    /// spacers between them (7), plus the browse button and its spacer (2).
    int panelChildren(WidgetTester tester) => tester
        .widget<Column>(
          find.descendant(
            of: find.byKey(const Key('location-permission-panel')),
            matching: find.byType(Column),
          ),
        )
        .children
        .length;

    testWidgets('the panel alone renders nothing below its actions', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LocationPermissionPanel(
            kind: LocationPanelKind.denied,
            onPrimary: () {},
          ),
        ),
      );
      expect(panelChildren(tester), 7);
      await tester.pumpWidget(
        _host(
          LocationPermissionPanel(
            kind: LocationPanelKind.denied,
            onPrimary: () {},
            onBrowseWithoutLocation: () {},
          ),
        ),
      );
      expect(panelChildren(tester), 9);
    });

    testWidgets('the gate passes no footer unless given one', (tester) async {
      await tester.pumpWidget(
        _host(_gate(FakeLocationService(status: LocationStatus.denied))),
      );
      await _settle(tester);
      expect(panelChildren(tester), 7);
      expect(
        tester
            .widget<LocationPermissionPanel>(
              find.byType(LocationPermissionPanel),
            )
            .footer,
        isNull,
      );
    });

    testWidgets('a given footer is rendered last', (tester) async {
      await tester.pumpWidget(
        _host(
          LocationGate(
            service: FakeLocationService(status: LocationStatus.denied),
            grantedBuilder: (context, p) => const SizedBox(),
            panelFooter: const Text('footer'),
          ),
        ),
      );
      await _settle(tester);
      expect(panelChildren(tester), 9);
      expect(find.text('footer'), findsOneWidget);
    });
  });

  group('LocationGate buttons', () {
    testWidgets('Allow location calls request() and opens the map on grant', (
      tester,
    ) async {
      final service = FakeLocationService(
        status: LocationStatus.denied,
        statusAfterRequest: LocationStatus.granted,
      );
      await tester.pumpWidget(_host(_gate(service)));
      await _settle(tester);

      await tester.tap(find.text('Allow location'));
      await _settle(tester);

      expect(service.requestCount, 1);
      expect(find.text('map 14.5995,120.9842'), findsOneWidget);
    });

    testWidgets('Allow location stays on the panel when refused again', (
      tester,
    ) async {
      final service = FakeLocationService(
        status: LocationStatus.denied,
        statusAfterRequest: LocationStatus.deniedForever,
      );
      await tester.pumpWidget(_host(_gate(service)));
      await _settle(tester);

      await tester.tap(find.text('Allow location'));
      await _settle(tester);

      expect(service.requestCount, 1);
      expect(find.text('Open app settings'), findsOneWidget);
      expect(find.text('Allow location'), findsNothing);
    });

    testWidgets('Open app settings calls openAppSettings() only', (
      tester,
    ) async {
      final service = FakeLocationService(status: LocationStatus.deniedForever);
      await tester.pumpWidget(_host(_gate(service)));
      await _settle(tester);

      await tester.tap(find.text('Open app settings'));
      await _settle(tester);

      expect(service.openAppSettingsCount, 1);
      expect(service.openLocationSettingsCount, 0);
      expect(service.requestCount, 0);
    });

    testWidgets('Open location settings calls openLocationSettings() only', (
      tester,
    ) async {
      final service = FakeLocationService(status: LocationStatus.servicesOff);
      await tester.pumpWidget(_host(_gate(service)));
      await _settle(tester);

      await tester.tap(find.text('Open location settings'));
      await _settle(tester);

      expect(service.openLocationSettingsCount, 1);
      expect(service.openAppSettingsCount, 0);
      expect(service.requestCount, 0);
    });

    testWidgets('Browse the map instead fires its callback', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          _gate(
            FakeLocationService(status: LocationStatus.denied),
            onBrowse: () => taps++,
          ),
        ),
      );
      await _settle(tester);

      await tester.tap(find.text('Browse the map instead'));
      await tester.pump();

      expect(taps, 1);
    });

    testWidgets('Browse the map instead is hidden without a callback', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(_gate(FakeLocationService(status: LocationStatus.denied))),
      );
      await _settle(tester);
      expect(find.text('Browse the map instead'), findsNothing);
    });
  });

  group('LocationGate errors', () {
    testWidgets('current() failing shows a retry panel', (tester) async {
      final service = _CountingService()
        ..currentError = TimeoutException('no fix');
      await tester.pumpWidget(_host(_gate(service)));
      await _settle(tester);

      expect(find.text("Couldn't get your location"), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('Retry re-runs the check and recovers', (tester) async {
      final service = _CountingService()
        ..currentError = TimeoutException('no fix');
      await tester.pumpWidget(_host(_gate(service)));
      await _settle(tester);

      service.currentError = null;
      await tester.tap(find.text('Retry'));
      await _settle(tester);

      expect(service.statusCalls, 2);
      expect(find.text('map 14.5995,120.9842'), findsOneWidget);
    });
  });

  group('ELE-90 busy retry', () {
    Finder panel() => find.byKey(const Key('location-permission-panel'));
    Finder spinner() => find.descendant(
      of: panel(),
      matching: find.byType(CircularProgressIndicator),
    );

    testWidgets('Retry keeps the panel, same size, with a busy button', (
      tester,
    ) async {
      final service = _RetryService();
      await tester.pumpWidget(_host(_gate(service, onBrowse: () {})));
      await _settle(tester);
      final before = tester.getSize(panel());
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pump();

      expect(panel(), findsOneWidget);
      expect(find.byKey(const Key('location-gate-loading')), findsNothing);
      expect(spinner(), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      expect(tester.getSize(panel()), before);
    });

    testWidgets('a second tap during the retry does nothing', (tester) async {
      final service = _RetryService();
      await tester.pumpWidget(_host(_gate(service)));
      await _settle(tester);

      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(service.statusCalls, 2);
      await tester.tap(spinner(), warnIfMissed: false);
      await tester.pump();
      expect(service.statusCalls, 2);
    });

    testWidgets('the result replaces the busy state', (tester) async {
      final service = _RetryService();
      await tester.pumpWidget(_host(_gate(service)));
      await _settle(tester);
      await tester.tap(find.text('Retry'));
      await tester.pump();

      service.pending.complete(LocationStatus.granted);
      await _settle(tester);
      expect(find.text('map 14.5995,120.9842'), findsOneWidget);
      expect(panel(), findsNothing);
    });

    testWidgets('a failed retry brings the Retry button back', (tester) async {
      final service = _RetryService();
      await tester.pumpWidget(_host(_gate(service)));
      await _settle(tester);
      await tester.tap(find.text('Retry'));
      await tester.pump();

      service.pending.completeError(TimeoutException('again'));
      await _settle(tester);
      expect(spinner(), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('Allow location shows the busy button while it asks', (
      tester,
    ) async {
      final service = _RequestService();
      await tester.pumpWidget(_host(_gate(service)));
      await _settle(tester);
      final before = tester.getSize(panel());

      await tester.tap(find.text('Allow location'));
      await tester.pump();

      expect(panel(), findsOneWidget);
      expect(spinner(), findsOneWidget);
      expect(tester.getSize(panel()), before);
      expect(service.requestCalls, 1);

      service.pending.complete(LocationStatus.denied);
      await _settle(tester);
      expect(spinner(), findsNothing);
      expect(find.text('Allow location'), findsOneWidget);
    });
  });

  group('LocationGate resume', () {
    testWidgets('re-checks status on resume and moves to granted', (
      tester,
    ) async {
      final service = _CountingService(status: LocationStatus.deniedForever);
      await tester.pumpWidget(_host(_gate(service)));
      await _settle(tester);
      expect(find.text('Open app settings'), findsOneWidget);

      // The user grants the permission in system settings, then returns.
      service.currentStatus = LocationStatus.granted;
      _lifecycle(tester, AppLifecycleState.inactive);
      _lifecycle(tester, AppLifecycleState.hidden);
      _lifecycle(tester, AppLifecycleState.paused);
      _lifecycle(tester, AppLifecycleState.hidden);
      _lifecycle(tester, AppLifecycleState.inactive);
      _lifecycle(tester, AppLifecycleState.resumed);
      await _settle(tester);

      expect(service.statusCalls, 2);
      expect(find.text('map 14.5995,120.9842'), findsOneWidget);
    });

    testWidgets('re-checks when location services get switched on', (
      tester,
    ) async {
      final service = _CountingService(status: LocationStatus.servicesOff);
      await tester.pumpWidget(_host(_gate(service)));
      await _settle(tester);

      service.currentStatus = LocationStatus.denied;
      _lifecycle(tester, AppLifecycleState.resumed);
      await _settle(tester);

      expect(find.text('Allow location'), findsOneWidget);
      expect(find.text('Open location settings'), findsNothing);
    });

    testWidgets('does not stack checks while one is in flight', (tester) async {
      final service = _GatedService();
      await tester.pumpWidget(_host(_gate(service)));
      await tester.pump();
      expect(service.statusCalls, 1);

      _lifecycle(tester, AppLifecycleState.resumed);
      _lifecycle(tester, AppLifecycleState.resumed);
      await tester.pump();
      expect(service.statusCalls, 1);

      service.release.complete();
      await _settle(tester);
      expect(find.text('Allow location'), findsOneWidget);
    });

    testWidgets('stops observing and ignores late results after dispose', (
      tester,
    ) async {
      final service = _GatedService();
      await tester.pumpWidget(_host(_gate(service)));
      await tester.pump();

      await tester.pumpWidget(_host(const SizedBox()));
      service.release.complete();
      await tester.pump();
      await tester.pump();

      _lifecycle(tester, AppLifecycleState.resumed);
      await tester.pump();
      expect(service.statusCalls, 1);
      expect(tester.takeException(), isNull);
    });
  });
}

/// status() waits on [release] so a check can be held in flight.
class _GatedService extends FakeLocationService {
  _GatedService() : super(status: LocationStatus.denied);

  final release = Completer<void>();
  int statusCalls = 0;

  @override
  Future<LocationStatus> status() async {
    statusCalls++;
    await release.future;
    return super.status();
  }
}

/// The first status() throws; the second waits on [pending].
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

/// Denied until request() resolves through [pending].
class _RequestService extends FakeLocationService {
  _RequestService() : super(status: LocationStatus.denied);

  final pending = Completer<LocationStatus>();
  int requestCalls = 0;

  @override
  Future<LocationStatus> request() {
    requestCalls++;
    return pending.future;
  }
}

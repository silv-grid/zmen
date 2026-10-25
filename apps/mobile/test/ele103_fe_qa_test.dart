import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/repositories/fake_address_lookup.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/profile/domain/address_lookup.dart';
import 'package:zmen_mobile/features/profile/presentation/edit_profile_page.dart';

import 'helpers/fake_app_services.dart';

const _empty = EditProfileData(name: 'Marcus Vance', age: '35');

class _GatedLookup implements AddressLookup {
  final pending = <Completer<AddressLookupResult>>[];

  @override
  Future<AddressLookupResult> addressFor(({double lat, double lon}) position) {
    final c = Completer<AddressLookupResult>();
    pending.add(c);
    return c.future;
  }
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is AppInputField && w.label == label),
  matching: find.byType(TextField),
);

String _text(WidgetTester tester, String label) =>
    tester.widget<TextField>(_field(label)).controller!.text;

Future<void> _frames(WidgetTester tester, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Opens Edit Profile from a launcher page, so it can be opened again.
Future<void> _open(
  WidgetTester tester, {
  required FakeLocationService location,
  required AddressLookup lookup,
  required EditProfileLoader loader,
  required EditProfileSaver saver,
  GlobalKey<NavigatorState>? navigatorKey,
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      navigatorKey: navigatorKey,
      builder: (context, child) => withFakeServices(
        child ?? const SizedBox.shrink(),
        location: location,
        addressLookup: lookup,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    EditProfilePage(loadProfile: loader, saveProfile: saver),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pump();
  await _frames(tester);
}

void main() {
  testWidgets('Save during the lookup saves the empty address and discards '
      'the late result', (tester) async {
    final lookup = _GatedLookup();
    final saved = <EditProfileData>[];
    final saving = Completer<void>();
    await _open(
      tester,
      location: FakeLocationService(),
      lookup: lookup,
      loader: () async => _empty,
      saver: (d) async {
        saved.add(d);
        await saving.future;
      },
    );
    expect(lookup.pending, hasLength(1));
    await tester.tap(find.text('Save Changes'));
    await tester.pump();
    // The result arrives while the save is in flight.
    lookup.pending.single.complete(const AddressFound('Late Street, Manila'));
    await _frames(tester);
    expect(_text(tester, 'Address'), isEmpty);
    expect(saved.single.address, isEmpty);
    saving.complete();
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(saved, hasLength(1));
    expect(find.byType(EditProfilePage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a result that lands before Save is what gets saved', (
    tester,
  ) async {
    final lookup = _GatedLookup();
    final saved = <EditProfileData>[];
    await _open(
      tester,
      location: FakeLocationService(),
      lookup: lookup,
      loader: () async => _empty,
      saver: (d) async => saved.add(d),
    );
    lookup.pending.single.complete(const AddressFound('Found Street, Manila'));
    await _frames(tester);
    expect(saved, isEmpty);
    await tester.tap(find.text('Save Changes'));
    await _frames(tester);
    expect(saved.single.address, 'Found Street, Manila');
  });

  testWidgets('each open does one lookup', (tester) async {
    final lookup = FakeAddressLookup();
    final nav = GlobalKey<NavigatorState>();
    await _open(
      tester,
      location: FakeLocationService(),
      lookup: lookup,
      loader: () async => _empty,
      saver: (_) async {},
      navigatorKey: nav,
    );
    expect(lookup.calls, 1);
    nav.currentState!.pop();
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.tap(find.text('open'));
    await tester.pump();
    await _frames(tester);
    expect(lookup.calls, 2);
    expect(_text(tester, 'Address'), 'Test Street, Manila');
  });

  testWidgets('typing while the profile load is failed blocks the lookup '
      'after a successful retry', (tester) async {
    var loads = 0;
    final lookup = FakeAddressLookup();
    await _open(
      tester,
      location: FakeLocationService(),
      lookup: lookup,
      loader: () async {
        loads++;
        if (loads == 1) throw StateError('offline');
        return _empty;
      },
      saver: (_) async {},
    );
    await tester.enterText(_field('Address'), 'Typed during failure');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(SnackBarAction, 'Retry'));
    await _frames(tester);
    expect(lookup.calls, 0);
    expect(_text(tester, 'Address'), 'Typed during failure');
  });

  testWidgets('a retry that returns a saved address shows it and does not '
      'look up', (tester) async {
    var loads = 0;
    final lookup = FakeAddressLookup();
    await _open(
      tester,
      location: FakeLocationService(),
      lookup: lookup,
      loader: () async {
        loads++;
        if (loads == 1) throw StateError('offline');
        return const EditProfileData(
          name: 'Marcus Vance',
          age: '35',
          address: '742 Evergreen Terrace',
        );
      },
      saver: (_) async {},
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(SnackBarAction, 'Retry'));
    await _frames(tester);
    expect(lookup.calls, 0);
    expect(_text(tester, 'Address'), '742 Evergreen Terrace');
  });

  testWidgets('coordinates are never shown or logged', (tester) async {
    final logs = <String>[];
    final previous = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
    final location = FakeLocationService(
      position: (lat: 14.123456, lon: 120.654321),
    );
    await _open(
      tester,
      location: location,
      lookup: FakeAddressLookup(),
      loader: () async => _empty,
      saver: (_) async {},
    );
    debugPrint = previous;
    expect(_text(tester, 'Address'), 'Test Street, Manila');
    expect(find.textContaining('14.1'), findsNothing);
    expect(find.textContaining('120.6'), findsNothing);
    expect(
      logs.where((l) => l.contains('14.12') || l.contains('120.65')),
      isEmpty,
    );
  });

  testWidgets('the permission is never requested, whatever the lookup does', (
    tester,
  ) async {
    final location = FakeLocationService();
    await _open(
      tester,
      location: location,
      lookup: FakeAddressLookup(
        const AddressUnavailable(AddressFailure.serviceError),
      ),
      loader: () async => _empty,
      saver: (_) async {},
    );
    expect(location.requestCount, 0);
    expect(location.openAppSettingsCount, 0);
    expect(location.openLocationSettingsCount, 0);
    expect(find.byType(SnackBar), findsNothing);
  });
}

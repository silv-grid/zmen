import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/services/session_address_lookup.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/repositories/fake_address_lookup.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/domain/location_service.dart';
import 'package:zmen_mobile/features/profile/domain/address_lookup.dart';
import 'package:zmen_mobile/features/profile/presentation/edit_profile_page.dart';

import 'helpers/fake_app_services.dart';

const _empty = EditProfileData(name: 'Marcus Vance', age: '35');
const _saved = EditProfileData(
  name: 'Marcus Vance',
  age: '35',
  address: '742 Evergreen Terrace',
);

/// A lookup the test resolves by hand.
class _GatedLookup implements AddressLookup {
  final pending = <Completer<AddressLookupResult>>[];

  int get calls => pending.length;

  @override
  Future<AddressLookupResult> addressFor(({double lat, double lon}) position) {
    final c = Completer<AddressLookupResult>();
    pending.add(c);
    return c.future;
  }
}

class _FailingLocation extends FakeLocationService {
  @override
  Future<({double lat, double lon})> current() async =>
      throw TimeoutException('no fix');
}

class _CountingLocation extends FakeLocationService {
  int fixes = 0;

  @override
  Future<({double lat, double lon})> current() {
    fixes++;
    return super.current();
  }
}

class _ThrowingLookup implements AddressLookup {
  int calls = 0;

  @override
  Future<AddressLookupResult> addressFor(({double lat, double lon}) position) {
    calls++;
    throw StateError('unexpected');
  }
}

class _Harness {
  _Harness({
    this.load = _empty,
    LocationService? location,
    AddressLookup? lookup,
  }) : location = location ?? FakeLocationService(),
       lookup = lookup ?? FakeAddressLookup();

  final EditProfileData load;
  final LocationService location;
  final AddressLookup lookup;
  final saved = <EditProfileData>[];
  final navigatorKey = GlobalKey<NavigatorState>();

  Future<void> pump(WidgetTester tester, {EditProfileLoader? loader}) async {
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
                  builder: (_) => EditProfilePage(
                    loadProfile: loader ?? () async => load,
                    saveProfile: (d) async => saved.add(d),
                  ),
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
    // Load, then status, fix and the lookup.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }
}

Finder _address() => find.descendant(
  of: find.byWidgetPredicate((w) => w is AppInputField && w.label == 'Address'),
  matching: find.byType(TextField),
);

String _addressText(WidgetTester tester) =>
    tester.widget<TextField>(_address()).controller!.text;

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.text('Save Changes'));
  await tester.pump();
  await _settle(tester);
}

void main() {
  testWidgets('granted location and an empty address fill the field', (
    tester,
  ) async {
    final h = _Harness();
    await h.pump(tester);
    expect(_addressText(tester), 'Test Street, Manila');
    expect((h.lookup as FakeAddressLookup).calls, 1);
    // No autosave.
    expect(h.saved, isEmpty);
    await _save(tester);
    expect(h.saved.single.address, 'Test Street, Manila');
  });

  testWidgets('a saved address is never overwritten or looked up', (
    tester,
  ) async {
    final h = _Harness(load: _saved);
    await h.pump(tester);
    expect(_addressText(tester), '742 Evergreen Terrace');
    expect((h.lookup as FakeAddressLookup).calls, 0);
  });

  testWidgets('an edit while the lookup runs wins over its result', (
    tester,
  ) async {
    final lookup = _GatedLookup();
    final h = _Harness(lookup: lookup);
    await h.pump(tester);
    expect(lookup.calls, 1);
    await tester.enterText(_address(), 'My own address');
    await tester.pump();
    lookup.pending.single.complete(const AddressFound('Found Street, Manila'));
    await _settle(tester);
    expect(_addressText(tester), 'My own address');
  });

  testWidgets('typing then clearing the field still counts as touched', (
    tester,
  ) async {
    final lookup = _GatedLookup();
    final h = _Harness(lookup: lookup);
    await h.pump(tester);
    await tester.enterText(_address(), 'x');
    await tester.pump();
    await tester.enterText(_address(), '');
    await tester.pump();
    lookup.pending.single.complete(const AddressFound('Found Street, Manila'));
    await _settle(tester);
    expect(_addressText(tester), isEmpty);
  });

  for (final status in [
    LocationStatus.denied,
    LocationStatus.deniedForever,
    LocationStatus.servicesOff,
  ]) {
    testWidgets('${status.name}: no lookup, no prompt, no notice', (
      tester,
    ) async {
      final location = FakeLocationService(status: status);
      final h = _Harness(location: location);
      await h.pump(tester);
      expect((h.lookup as FakeAddressLookup).calls, 0);
      expect(location.requestCount, 0);
      expect(find.byType(SnackBar), findsNothing);
      await tester.enterText(_address(), 'Typed');
      await _save(tester);
      expect(h.saved.single.address, 'Typed');
    });
  }

  for (final reason in AddressFailure.values) {
    testWidgets('${reason.name} leaves the field editable and Save working', (
      tester,
    ) async {
      final h = _Harness(lookup: FakeAddressLookup(AddressUnavailable(reason)));
      await h.pump(tester);
      expect((h.lookup as FakeAddressLookup).calls, 1);
      expect(_addressText(tester), isEmpty);
      expect(find.byType(SnackBar), findsNothing);
      await tester.enterText(_address(), 'Typed');
      await _save(tester);
      expect(h.saved.single.address, 'Typed');
    });
  }

  testWidgets('a failing current() leaves editing and saving untouched', (
    tester,
  ) async {
    final h = _Harness(location: _FailingLocation());
    await h.pump(tester);
    expect((h.lookup as FakeAddressLookup).calls, 0);
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.enterText(_address(), 'Typed');
    await _save(tester);
    expect(h.saved.single.address, 'Typed');
  });

  testWidgets('a lookup that throws is swallowed', (tester) async {
    final lookup = _ThrowingLookup();
    final h = _Harness(lookup: lookup);
    await h.pump(tester);
    expect(lookup.calls, 1);
    expect(tester.takeException(), isNull);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('leaving the page during the lookup is safe', (tester) async {
    final lookup = _GatedLookup();
    final h = _Harness(lookup: lookup);
    await h.pump(tester);
    expect(lookup.calls, 1);
    h.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    lookup.pending.single.complete(const AddressFound('Found Street, Manila'));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(EditProfilePage), findsNothing);
  });

  testWidgets('a failed profile load does not look up, a retry does once', (
    tester,
  ) async {
    var loads = 0;
    final h = _Harness();
    await h.pump(
      tester,
      loader: () async {
        loads++;
        if (loads == 1) throw StateError('offline');
        return _empty;
      },
    );
    // The saved address is unknown: filling it could replace the real one.
    expect((h.lookup as FakeAddressLookup).calls, 0);
    expect(_addressText(tester), isEmpty);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(SnackBarAction, 'Retry'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect((h.lookup as FakeAddressLookup).calls, 1);
    expect(_addressText(tester), 'Test Street, Manila');
  });

  testWidgets('one call per open, however often the page rebuilds', (
    tester,
  ) async {
    final h = _Harness();
    await h.pump(tester);
    await tester.enterText(_address(), '');
    await tester.enterText(
      find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is AppInputField && w.label == 'Username',
        ),
        matching: find.byType(TextField),
      ),
      'Marcus V',
    );
    await _settle(tester);
    expect((h.lookup as FakeAddressLookup).calls, 1);
  });

  group('progress hint (ELE-112)', () {
    const hint = 'Finding your address...';

    testWidgets('shows while the lookup runs and goes with the result', (
      tester,
    ) async {
      final lookup = _GatedLookup();
      final h = _Harness(lookup: lookup);
      await h.pump(tester);
      expect(find.text(hint), findsOneWidget);
      expect(_addressText(tester), isEmpty);
      lookup.pending.single.complete(const AddressFound('Found Street'));
      await _settle(tester);
      expect(find.text(hint), findsNothing);
      expect(_addressText(tester), 'Found Street');
    });

    testWidgets('goes when the lookup fails', (tester) async {
      final lookup = _GatedLookup();
      final h = _Harness(lookup: lookup);
      await h.pump(tester);
      expect(find.text(hint), findsOneWidget);
      lookup.pending.single.complete(
        const AddressUnavailable(AddressFailure.timeout),
      );
      await _settle(tester);
      expect(find.text(hint), findsNothing);
    });

    testWidgets('goes when the user types, and the field stays editable', (
      tester,
    ) async {
      final lookup = _GatedLookup();
      final h = _Harness(lookup: lookup);
      await h.pump(tester);
      expect(find.text(hint), findsOneWidget);
      await tester.enterText(_address(), 'Mine');
      await tester.pump();
      expect(find.text(hint), findsNothing);
      expect(_addressText(tester), 'Mine');
    });

    testWidgets('never shows when no lookup will run', (tester) async {
      final h = _Harness(
        location: FakeLocationService(status: LocationStatus.denied),
      );
      await h.pump(tester);
      expect(find.text(hint), findsNothing);
      final saved = _Harness(load: _saved);
      await saved.pump(tester);
      expect(find.text(hint), findsNothing);
    });

    testWidgets('exposes loading semantics', (tester) async {
      final lookup = _GatedLookup();
      final h = _Harness(lookup: lookup);
      await h.pump(tester);
      expect(find.bySemanticsLabel(hint), findsOneWidget);
    });
  });

  group('one lookup per app session (ELE-112)', () {
    Future<void> reopen(WidgetTester tester, _Harness h) async {
      h.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pump();
      // Only the profile load; nothing else may be awaited for the fill.
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets('reopening reuses the result: no extra fix or call, instant', (
      tester,
    ) async {
      final inner = FakeAddressLookup();
      final location = _CountingLocation();
      final h = _Harness(
        location: location,
        lookup: SessionAddressLookup(inner),
      );
      await h.pump(tester);
      expect(_addressText(tester), 'Test Street, Manila');
      await reopen(tester, h);
      expect(_addressText(tester), 'Test Street, Manila');
      await reopen(tester, h);
      expect(_addressText(tester), 'Test Street, Manila');
      expect(inner.calls, 1);
      expect(location.fixes, 1);
      expect(find.text('Finding your address...'), findsNothing);
      expect(h.saved, isEmpty);
    });

    testWidgets('a reused result never replaces what the user typed', (
      tester,
    ) async {
      final h = _Harness(lookup: SessionAddressLookup(FakeAddressLookup()));
      await h.pump(tester);
      await reopen(tester, h);
      await tester.enterText(_address(), 'Mine');
      await tester.pump();
      expect(_addressText(tester), 'Mine');
    });

    testWidgets('a failed lookup is not retried on reopen', (tester) async {
      final inner = FakeAddressLookup(
        const AddressUnavailable(AddressFailure.offline),
      );
      final location = _CountingLocation();
      final h = _Harness(
        location: location,
        lookup: SessionAddressLookup(inner),
      );
      await h.pump(tester);
      await reopen(tester, h);
      await reopen(tester, h);
      expect(inner.calls, 1);
      expect(location.fixes, 1);
      expect(_addressText(tester), isEmpty);
      expect(find.text('Finding your address...'), findsNothing);
    });

    testWidgets(
      'reopening while the first lookup runs does not start another',
      (tester) async {
        final inner = _GatedLookup();
        final h = _Harness(lookup: SessionAddressLookup(inner));
        await h.pump(tester);
        await reopen(tester, h);
        expect(inner.calls, 1);
        inner.pending.single.complete(const AddressFound('Found Street'));
        await _settle(tester);
        expect(_addressText(tester), 'Found Street');
      },
    );
  });
}

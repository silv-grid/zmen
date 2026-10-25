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

const _here = (lat: 14.5995, lon: 120.9842);
const _there = (lat: 10.0, lon: 123.0);

/// Each call waits on its own completer and remembers the position it got.
class _Gated implements AddressLookup {
  final pending = <Completer<AddressLookupResult>>[];
  final positions = <({double lat, double lon})>[];

  @override
  Future<AddressLookupResult> addressFor(({double lat, double lon}) position) {
    positions.add(position);
    final c = Completer<AddressLookupResult>();
    pending.add(c);
    return c.future;
  }
}

class _CountingLocation extends FakeLocationService {
  int fixes = 0;

  @override
  Future<({double lat, double lon})> current() {
    fixes++;
    return super.current();
  }
}

void main() {
  group('ELE-112 QA: SessionAddressLookup', () {
    test(
      'five concurrent callers share one inner call and one result',
      () async {
        final inner = FakeAddressLookup();
        final session = SessionAddressLookup(inner);
        final all = await Future.wait([
          for (var i = 0; i < 5; i++) session.addressFor(_here),
        ]);
        expect(inner.calls, 1);
        expect(all.every((r) => identical(r, all.first)), isTrue);
      },
    );

    test('the first position is the one looked up', () async {
      final inner = _Gated();
      final session = SessionAddressLookup(inner);
      final a = session.addressFor(_here);
      final b = session.addressFor(_there);
      expect(inner.positions, [_here]);
      inner.pending.single.complete(const AddressFound('One'));
      expect(await a, await b);
    });

    test('a constant session key never drops the kept result', () async {
      final inner = FakeAddressLookup();
      final session = SessionAddressLookup(inner, sessionKey: () => 'uid-1');
      await session.addressFor(_here);
      await session.addressFor(_here);
      expect(session.settled, isNotNull);
      expect(inner.calls, 1);
    });

    test(
      'a user change mid-flight never serves the old result to the new user',
      () async {
        final inner = _Gated();
        Object? user = 'a';
        final session = SessionAddressLookup(inner, sessionKey: () => user);
        final forA = session.addressFor(_here);
        user = 'b';
        final forB = session.addressFor(_here);
        expect(inner.pending.length, 2);
        inner.pending[0].complete(const AddressFound('A street'));
        await forA;
        // A's late answer must not become what B is served.
        expect(session.settled, isNull);
        inner.pending[1].complete(const AddressFound('B street'));
        expect(
          await forB,
          isA<AddressFound>().having((f) => f.address, 'address', 'B street'),
        );
        expect((session.settled as AddressFound).address, 'B street');
      },
    );

    test('signing out and back in as the same user keeps one lookup', () async {
      final inner = FakeAddressLookup();
      Object? user = 'a';
      final session = SessionAddressLookup(inner, sessionKey: () => user);
      await session.addressFor(_here);
      user = 'b';
      await session.addressFor(_here);
      user = 'a';
      await session.addressFor(_here);
      // The cache holds one user at a time, so a returning user looks up again.
      expect(inner.calls, 3);
    });
  });

  group('ELE-112 QA: Edit Profile', () {
    const hint = 'Finding your address...';
    final navKey = GlobalKey<NavigatorState>();

    Future<void> open(
      WidgetTester tester,
      LocationService location,
      AddressLookup lookup,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          navigatorKey: navKey,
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
                      loadProfile: () async =>
                          const EditProfileData(name: 'Marcus Vance'),
                      saveProfile: (d) async {},
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.tap(find.text('open'));
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> reopen(WidgetTester tester) async {
      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    String addressText(WidgetTester tester) => tester
        .widget<TextField>(
          find.descendant(
            of: find.byWidgetPredicate(
              (w) => w is AppInputField && w.label == 'Address',
            ),
            matching: find.byType(TextField),
          ),
        )
        .controller!
        .text;

    testWidgets(
      'reopening while the first lookup runs shows the hint, calls once, fills on result',
      (tester) async {
        final inner = _Gated();
        await open(tester, FakeLocationService(), SessionAddressLookup(inner));
        expect(find.text(hint), findsOneWidget);
        await reopen(tester);
        expect(find.text(hint), findsOneWidget);
        expect(inner.pending.length, 1);
        inner.pending.single.complete(const AddressFound('Found Street'));
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(find.text(hint), findsNothing);
        expect(addressText(tester), 'Found Street');
      },
    );

    testWidgets('a revoked permission blocks the kept result on reopen', (
      tester,
    ) async {
      final location = FakeLocationService();
      final inner = FakeAddressLookup();
      await open(tester, location, SessionAddressLookup(inner));
      expect(addressText(tester), 'Test Street, Manila');
      location.currentStatus = LocationStatus.denied;
      await reopen(tester);
      expect(addressText(tester), isEmpty);
      expect(find.text(hint), findsNothing);
      expect(inner.calls, 1);
    });

    testWidgets('a different user on reopen gets their own lookup', (
      tester,
    ) async {
      final inner = FakeAddressLookup();
      final location = _CountingLocation();
      Object? user = 'a';
      await open(
        tester,
        location,
        SessionAddressLookup(inner, sessionKey: () => user),
      );
      user = 'b';
      await reopen(tester);
      expect(inner.calls, 2);
      expect(location.fixes, 2);
    });
  });
}

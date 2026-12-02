import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/services/session_address_lookup.dart';
import 'package:zmen_mobile/data/repositories/fake_address_lookup.dart';
import 'package:zmen_mobile/features/profile/domain/address_lookup.dart';

const _here = (lat: 14.5995, lon: 120.9842);

void main() {
  test('many lookups reach the inner lookup once', () async {
    final inner = FakeAddressLookup();
    final session = SessionAddressLookup(inner);
    expect(session.settled, isNull);
    final first = await session.addressFor(_here);
    final second = await session.addressFor(_here);
    expect(inner.calls, 1);
    expect(first, same(second));
    expect(session.settled, same(first));
  });

  test('a lookup still running is shared, not repeated', () async {
    final gate = Completer<AddressLookupResult>();
    final inner = _GatedLookup(gate);
    final session = SessionAddressLookup(inner);
    final a = session.addressFor(_here);
    final b = session.addressFor(_here);
    expect(inner.calls, 1);
    expect(session.settled, isNull);
    gate.complete(const AddressFound('Found'));
    expect(await a, await b);
  });

  test('a failure is kept for the session, not retried', () async {
    final inner = FakeAddressLookup(
      const AddressUnavailable(AddressFailure.offline),
    );
    final session = SessionAddressLookup(inner);
    await session.addressFor(_here);
    final again = await session.addressFor(_here);
    expect(inner.calls, 1);
    expect(again, isA<AddressUnavailable>());
  });

  test('a thrown lookup counts as a failed one and is not retried', () async {
    final session = SessionAddressLookup(_ThrowingLookup());
    expect(await session.addressFor(_here), isA<AddressUnavailable>());
    expect(await session.addressFor(_here), isA<AddressUnavailable>());
    expect(session.settled, isA<AddressUnavailable>());
  });

  test('another signed-in user starts a new session', () async {
    final inner = FakeAddressLookup();
    Object? user = 'a';
    final session = SessionAddressLookup(inner, sessionKey: () => user);
    await session.addressFor(_here);
    expect(session.settled, isNotNull);
    user = 'b';
    expect(session.settled, isNull);
    await session.addressFor(_here);
    expect(inner.calls, 2);
  });
}

class _GatedLookup implements AddressLookup {
  _GatedLookup(this.gate);
  final Completer<AddressLookupResult> gate;
  int calls = 0;

  @override
  Future<AddressLookupResult> addressFor(({double lat, double lon}) position) {
    calls++;
    return gate.future;
  }
}

class _ThrowingLookup implements AddressLookup {
  @override
  Future<AddressLookupResult> addressFor(({double lat, double lon}) position) =>
      throw StateError('boom');
}

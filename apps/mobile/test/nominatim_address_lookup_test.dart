import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zmen_mobile/data/repositories/fake_address_lookup.dart';
import 'package:zmen_mobile/data/services/nominatim_address_lookup.dart';
import 'package:zmen_mobile/features/profile/domain/address_lookup.dart';

const _here = (lat: 14.59951234, lon: 120.98422234);

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

Future<AddressLookupResult> _run(
  FutureOr<http.Response> Function(http.Request) handler, {
  Duration timeout = const Duration(seconds: 8),
}) => NominatimAddressLookup(
  httpClient: MockClient((r) async => handler(r)),
  timeout: timeout,
).addressFor(_here);

void _expectFailure(AddressLookupResult r, AddressFailure reason) {
  expect(r, isA<AddressUnavailable>());
  expect((r as AddressUnavailable).reason, reason);
}

void main() {
  test('builds a short address from the parts, not display_name', () async {
    final r = await _run(
      (_) => _json({
        'display_name': 'Very long OSM chain, Philippines',
        'address': {
          'house_number': '12',
          'road': 'Rizal Avenue',
          'suburb': 'Sampaloc',
          'city': 'Manila',
          'state': 'Metro Manila',
          'country': 'Philippines',
          'postcode': '1008',
        },
      }),
    );

    expect(
      (r as AddressFound).address,
      '12 Rizal Avenue, Sampaloc, Manila, Metro Manila',
    );
  });

  test('skips missing parts and falls back to town', () async {
    final r = await _run(
      (_) => _json({
        'address': {'town': 'Baliuag', 'state': 'Central Luzon'},
      }),
    );

    expect((r as AddressFound).address, 'Baliuag, Central Luzon');
  });

  test(
    'sends the app User-Agent and coordinates rounded to 4 decimals',
    () async {
      late http.Request sent;
      await _run((request) {
        sent = request;
        return _json({'error': 'Unable to geocode'});
      });

      expect(sent.headers['user-agent'], 'health.zmen.zmen_mobile');
      expect(sent.url.host, 'nominatim.openstreetmap.org');
      expect(sent.url.queryParameters['lat'], '14.5995');
      expect(sent.url.queryParameters['lon'], '120.9842');
      expect(sent.url.toString(), isNot(contains('14.59951')));
    },
  );

  test('an error body means noResult', () async {
    _expectFailure(
      await _run((_) => _json({'error': 'Unable to geocode'})),
      AddressFailure.noResult,
    );
  });

  test('an address with no usable parts means noResult', () async {
    _expectFailure(
      await _run(
        (_) => _json({
          'address': {'country': 'Philippines'},
        }),
      ),
      AddressFailure.noResult,
    );
  });

  for (final status in [429, 500, 503, 403]) {
    test('HTTP $status means serviceError', () async {
      _expectFailure(
        await _run((_) => _json({}, status)),
        AddressFailure.serviceError,
      );
    });
  }

  test('malformed JSON and non-object JSON mean serviceError', () async {
    _expectFailure(
      await _run((_) => http.Response('<html>', 200)),
      AddressFailure.serviceError,
    );
    _expectFailure(
      await _run((_) => _json([1, 2])),
      AddressFailure.serviceError,
    );
  });

  test('a hung request means timeout', () async {
    _expectFailure(
      await _run(
        (_) => Completer<http.Response>().future,
        timeout: const Duration(milliseconds: 20),
      ),
      AddressFailure.timeout,
    );
  });

  test('transport errors mean offline', () async {
    _expectFailure(
      await _run((_) => throw http.ClientException('no route')),
      AddressFailure.offline,
    );
  });

  test('failures are not retried', () async {
    var calls = 0;
    await _run((_) {
      calls++;
      return _json({}, 503);
    });

    expect(calls, 1);
  });

  test(
    'FakeAddressLookup returns the scripted result and counts calls',
    () async {
      final fake = FakeAddressLookup(
        const AddressUnavailable(AddressFailure.offline),
      );

      _expectFailure(await fake.addressFor(_here), AddressFailure.offline);
      expect(fake.calls, 1);
    },
  );
}

// QA2 for ELE-103 (backend part): NominatimAddressLookup gaps beyond
// test/nominatim_address_lookup_test.dart.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zmen_mobile/data/services/nominatim_address_lookup.dart';
import 'package:zmen_mobile/features/profile/domain/address_lookup.dart';

const _here = (lat: 14.59951234, lon: 120.98422234);

http.Response _json(Object? body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

Future<AddressLookupResult> _run(
  FutureOr<http.Response> Function(http.Request) handler, {
  ({double lat, double lon}) at = _here,
}) => NominatimAddressLookup(
  httpClient: MockClient((r) async => handler(r)),
).addressFor(at);

void _expectFailure(AddressLookupResult r, AddressFailure reason) {
  expect(r, isA<AddressUnavailable>());
  expect((r as AddressUnavailable).reason, reason);
}

void main() {
  group('request shape', () {
    test('GET https /reverse with exactly the contract parameters', () async {
      late http.Request sent;
      await _run((request) {
        sent = request;
        return _json({'error': 'x'});
      });

      expect(sent.method, 'GET');
      expect(sent.url.scheme, 'https');
      expect(sent.url.host, 'nominatim.openstreetmap.org');
      expect(sent.url.path, '/reverse');
      expect(sent.url.queryParameters, {
        'format': 'jsonv2',
        'lat': '14.5995',
        'lon': '120.9842',
        'zoom': '18',
        'addressdetails': '1',
        'accept-language': 'en',
      });
    });

    test('negative coordinates keep their sign and 4 decimals', () async {
      late http.Request sent;
      await _run((request) {
        sent = request;
        return _json({'error': 'x'});
      }, at: (lat: -33.86881234, lon: -151.20929876));

      expect(sent.url.queryParameters['lat'], '-33.8688');
      expect(sent.url.queryParameters['lon'], '-151.2093');
    });

    test('rounding edges stay plain decimals, never exponent form', () async {
      final cases = <({double lat, double lon})>[
        (lat: 0.00004, lon: -0.00004),
        (lat: 1e-9, lon: -1e-9),
        (lat: 90, lon: 180),
        (lat: -90, lon: -180),
        (lat: 14.99996, lon: 120.00004),
      ];
      final plain = RegExp(r'^-?\d+\.\d{4}$');
      for (final at in cases) {
        late http.Request sent;
        await _run((request) {
          sent = request;
          return _json({'error': 'x'});
        }, at: at);
        final lat = sent.url.queryParameters['lat']!;
        final lon = sent.url.queryParameters['lon']!;
        expect(lat, matches(plain), reason: 'lat for $at');
        expect(lon, matches(plain), reason: 'lon for $at');
        expect(double.parse(lat), closeTo(at.lat, 0.00006));
        expect(double.parse(lon), closeTo(at.lon, 0.00006));
      }
    });

    test(
      '14.99996 rounds up to 15.0000 (carry across the integer part)',
      () async {
        late http.Request sent;
        await _run((request) {
          sent = request;
          return _json({'error': 'x'});
        }, at: (lat: 14.99996, lon: 0));
        expect(sent.url.queryParameters['lat'], '15.0000');
      },
    );

    test('the full-precision position never appears in the request', () async {
      late http.Request sent;
      await _run((request) {
        sent = request;
        return _json({'error': 'x'});
      });
      final text = '${sent.url} ${sent.headers}';
      expect(text, isNot(contains('59951234')));
      expect(text, isNot(contains('98422234')));
    });
  });

  group('response parsing gaps', () {
    test('200 with an empty address object is noResult', () async {
      _expectFailure(
        await _run((_) => _json({'address': <String, dynamic>{}})),
        AddressFailure.noResult,
      );
    });

    test('200 with no address and no error is noResult', () async {
      _expectFailure(
        await _run((_) => _json({'place_id': 1})),
        AddressFailure.noResult,
      );
    });

    test('address of the wrong type is noResult, not a crash', () async {
      for (final bad in <Object?>[
        'text',
        5,
        [1, 2],
        null,
        true,
      ]) {
        _expectFailure(
          await _run((_) => _json({'address': bad})),
          AddressFailure.noResult,
        );
      }
    });

    test('an error field wins over a usable address', () async {
      _expectFailure(
        await _run(
          (_) => _json({
            'error': 'Unable to geocode',
            'address': {'road': 'Rizal Avenue'},
          }),
        ),
        AddressFailure.noResult,
      );
    });

    test('display_name alone is never used as the address', () async {
      _expectFailure(
        await _run((_) => _json({'display_name': 'Somewhere, Philippines'})),
        AddressFailure.noResult,
      );
      _expectFailure(
        await _run(
          (_) => _json({
            'display_name': 'Somewhere, Philippines',
            'address': {'country': 'Philippines', 'postcode': '1000'},
          }),
        ),
        AddressFailure.noResult,
      );
    });

    test(
      'blank and non-string parts are ignored, real ones are trimmed',
      () async {
        final r = await _run(
          (_) => _json({
            'address': {
              'road': '   ',
              'suburb': 42,
              'neighbourhood': '  Poblacion ',
              'city': '',
              'town': ' Baliuag',
              'state': null,
              'province': 'Bulacan ',
            },
          }),
        );
        expect((r as AddressFound).address, 'Poblacion, Baliuag, Bulacan');
      },
    );

    test('only blank parts is noResult', () async {
      _expectFailure(
        await _run(
          (_) => _json({
            'address': {'road': ' ', 'city': '', 'state': '  '},
          }),
        ),
        AddressFailure.noResult,
      );
    });

    test(
      'contract priority: suburb before neighbourhood, city before town',
      () async {
        final r = await _run(
          (_) => _json({
            'address': {
              'road': 'Mabini St',
              'neighbourhood': 'N',
              'suburb': 'S',
              'town': 'T',
              'city': 'C',
              'municipality': 'M',
              'state': 'St',
            },
          }),
        );
        expect((r as AddressFound).address, 'Mabini St, S, C, St');
      },
    );

    test('municipality is used when city and town are absent', () async {
      final r = await _run(
        (_) => _json({
          'address': {'road': 'Mabini St', 'municipality': 'Bocaue'},
        }),
      );
      expect((r as AddressFound).address, 'Mabini St, Bocaue');
    });

    test('non-ASCII names survive a UTF-8 body', () async {
      final bytes = utf8.encode(
        jsonEncode({
          'address': {'road': 'Calle Peñafrancia', 'city': 'Parañaque'},
        }),
      );
      final r = await _run(
        (_) => http.Response.bytes(
          bytes,
          200,
          headers: {'content-type': 'application/json; charset=UTF-8'},
        ),
      );
      expect((r as AddressFound).address, 'Calle Peñafrancia, Parañaque');
    });

    test(
      'top-level null, string, number and empty body are serviceError',
      () async {
        for (final body in ['null', '"text"', '7', '', '   ', '{']) {
          _expectFailure(
            await _run((_) => http.Response(body, 200)),
            AddressFailure.serviceError,
          );
        }
      },
    );
  });

  group('status codes other than 200', () {
    for (final status in [201, 204, 301, 302, 304, 400, 401, 404, 408, 502]) {
      test('HTTP $status is serviceError', () async {
        _expectFailure(
          await _run(
            (_) => _json({
              'address': {'road': 'Looks Fine'},
            }, status),
          ),
          AddressFailure.serviceError,
        );
      });
    }

    test(
      'a non-200 status never yields an address even with a good body',
      () async {
        final r = await _run(
          (_) => _json({
            'address': {'road': 'Rizal Avenue'},
          }, 429),
        );
        expect(r, isNot(isA<AddressFound>()));
      },
    );
  });

  group('transport failures', () {
    test('SocketException and HandshakeException are offline', () async {
      _expectFailure(
        await _run((_) => throw const SocketException('unreachable')),
        AddressFailure.offline,
      );
      _expectFailure(
        await _run((_) => throw const HandshakeException('bad cert')),
        AddressFailure.offline,
      );
    });

    testWidgets('default timeout is 8 s and the call is made once', (
      tester,
    ) async {
      var calls = 0;
      final lookup = NominatimAddressLookup(
        httpClient: MockClient((_) {
          calls++;
          return Completer<http.Response>().future;
        }),
      );
      AddressLookupResult? result;
      unawaited(lookup.addressFor(_here).then((r) => result = r));

      await tester.pump(const Duration(milliseconds: 7999));
      expect(result, isNull);
      await tester.pump(const Duration(milliseconds: 2));
      _expectFailure(result!, AddressFailure.timeout);

      await tester.pump(const Duration(seconds: 60));
      expect(calls, 1);
    });

    test(
      'a late answer after the timeout does not throw or change the result',
      () async {
        final late = Completer<http.Response>();
        final lookup = NominatimAddressLookup(
          httpClient: MockClient((_) => late.future),
          timeout: const Duration(milliseconds: 10),
        );
        final result = await lookup.addressFor(_here);
        _expectFailure(result, AddressFailure.timeout);
        late.complete(
          _json({
            'address': {'road': 'Late Rd'},
          }),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
      },
    );
  });

  group('privacy', () {
    final coords = RegExp(r'14\.59|120\.98');

    test('nothing is printed or debugPrinted on any path', () async {
      final printed = <String>[];
      final oldDebugPrint = debugPrint;
      debugPrint = (String? m, {int? wrapWidth}) => printed.add(m ?? '');
      addTearDown(() => debugPrint = oldDebugPrint);

      await runZoned(
        () async {
          final handlers = <FutureOr<http.Response> Function(http.Request)>[
            (_) => _json({
              'address': {'road': 'Rizal Avenue'},
            }),
            (_) => _json({'error': 'x'}),
            (_) => _json({}, 503),
            (_) => http.Response('<html>', 200),
            (r) => throw http.ClientException('failed', r.url),
            (r) => throw SocketException('down', address: null),
          ];
          for (final h in handlers) {
            await _run(h);
          }
          await NominatimAddressLookup(
            httpClient: MockClient((_) => Completer<http.Response>().future),
            timeout: const Duration(milliseconds: 5),
          ).addressFor(_here);
        },
        zoneSpecification: ZoneSpecification(
          print: (self, parent, zone, line) => printed.add(line),
        ),
      );

      expect(printed, isEmpty);
    });

    test(
      'a client exception that embeds the URL does not escape or leak',
      () async {
        final result = await _run(
          (r) =>
              throw http.ClientException('Failed host lookup: ${r.url}', r.url),
        );
        _expectFailure(result, AddressFailure.offline);
        expect(result.toString(), isNot(matches(coords)));
      },
    );

    test('result values carry no coordinates', () async {
      final found = await _run(
        (_) => _json({
          'address': {'road': 'Rizal Avenue', 'city': 'Manila'},
        }),
      );
      expect((found as AddressFound).address, isNot(matches(coords)));
    });
  });
}

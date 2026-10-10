import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zmen_mobile/data/services/overpass_client.dart';

// Characterization tests: they pin OverpassClient as it behaves at
// baseline-handoff. Update them only when behavior is changed on purpose.

http.Response _elements(
  List<Map<String, dynamic>> elements, [
  int status = 200,
]) => http.Response(jsonEncode({'elements': elements}), status);

Map<String, dynamic> _node(
  num id,
  num? lat,
  num? lon, {
  Map<String, dynamic> tags = const {'amenity': 'hospital', 'name': 'H'},
}) => {'type': 'node', 'id': id, 'lat': ?lat, 'lon': ?lon, 'tags': tags};

OverpassClient _client(http.Response Function(http.Request) handler) =>
    OverpassClient(httpClient: MockClient((r) async => handler(r)));

void main() {
  group('request', () {
    late http.Request captured;
    late String query;

    Future<void> run({
      double lat = 14.5995,
      double lon = 120.9842,
      double? radius,
    }) async {
      final client = _client((r) {
        captured = r;
        query = r.bodyFields['data']!;
        return _elements([]);
      });
      if (radius == null) {
        await client.findNearby(lat: lat, lon: lon);
      } else {
        await client.findNearby(lat: lat, lon: lon, radiusMeters: radius);
      }
    }

    test('POSTs a form field "data" to the public Overpass endpoint', () async {
      await run();

      expect(captured.method, 'POST');
      expect(
        captured.url.toString(),
        'https://overpass-api.de/api/interpreter',
      );
      expect(captured.bodyFields.keys, ['data']);
    });

    test('query uses json output, 25s server timeout and 40 results', () async {
      await run();

      expect(query, startsWith('[out:json][timeout:25];'));
      expect(query, contains('out center 40;'));
    });

    test('query contains exactly the four current tag clauses', () async {
      await run(lat: 10, lon: 20, radius: 5000);

      expect(
        query,
        contains('node["amenity"="hospital"](around:5000.0,10.0,20.0);'),
      );
      expect(
        query,
        contains('way["amenity"="hospital"](around:5000.0,10.0,20.0);'),
      );
      expect(
        query,
        contains(
          'node["healthcare:speciality"="urology"](around:5000.0,10.0,20.0);',
        ),
      );
      expect(
        query,
        contains(
          'node["amenity"="doctors"]["healthcare:speciality"~"urology"]'
          '(around:5000.0,10.0,20.0);',
        ),
      );
      expect('around:'.allMatches(query), hasLength(4));
    });

    test('the default radius is 15000 m, interpolated as a double', () async {
      await run();

      expect('around:15000.0,'.allMatches(query), hasLength(4));
    });

    test('coordinates are sent unrounded', () async {
      await run(lat: 14.599512, lon: 120.984222);

      expect(query, contains('around:15000.0,14.599512,120.984222'));
    });
  });

  group('failure', () {
    test('a non-200 status throws an Exception naming the status', () async {
      for (final status in [204, 400, 429, 504]) {
        final client = _client((_) => http.Response('', status));
        await expectLater(
          client.findNearby(lat: 1, lon: 1),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'message',
              contains('Overpass API returned $status'),
            ),
          ),
        );
      }
    });

    test('an invalid JSON body throws a FormatException', () async {
      final client = _client((_) => http.Response('<html>', 200));
      await expectLater(
        client.findNearby(lat: 1, lon: 1),
        throwsA(isA<FormatException>()),
      );
    });

    test('a body without "elements" gives an empty list', () async {
      final client = _client((_) => http.Response('{}', 200));
      expect(await client.findNearby(lat: 1, lon: 1), isEmpty);
    });

    testWidgets('gives up after 30 seconds', (tester) async {
      final client = OverpassClient(
        httpClient: MockClient((_) => Completer<http.Response>().future),
      );
      Object? error;
      client
          .findNearby(lat: 1, lon: 1)
          .then(
            (_) {},
            onError: (e) {
              error = e;
            },
          );

      await tester.pump(const Duration(seconds: 29));
      expect(error, isNull);
      await tester.pump(const Duration(seconds: 2));
      expect(error, isA<TimeoutException>());
    });
  });

  group('parsing', () {
    test('reads lat/lon from nodes and center from ways', () async {
      final client = _client(
        (_) => _elements([
          _node(1, 10, 20),
          {
            'type': 'way',
            'id': 2,
            'center': {'lat': 11.5, 'lon': 21.5},
            'tags': {'amenity': 'hospital'},
          },
        ]),
      );

      final result = await client.findNearby(lat: 10, lon: 20);

      expect(result.map((f) => f.id), ['node/1', 'way/2']);
      expect(result[1].lat, 11.5);
      expect(result[1].lon, 21.5);
    });

    test('maps name, category, phone and address', () async {
      final client = _client(
        (_) => _elements([
          _node(
            1,
            10,
            20,
            tags: {
              'amenity': 'hospital',
              'name': 'City Hospital',
              'contact:phone': '+63 2 1111',
              'addr:street': 'Rizal St',
              'addr:city': 'Manila',
            },
          ),
          _node(
            2,
            10.1,
            20,
            tags: {
              'healthcare:speciality': 'urology',
              'amenity': 'doctors',
              'phone': '+63 2 2222',
              'contact:phone': 'ignored',
            },
          ),
          _node(3, 10.2, 20, tags: {'amenity': 'clinic', 'name': '  '}),
        ]),
      );

      final result = await client.findNearby(lat: 10, lon: 20);

      expect(result[0].name, 'City Hospital');
      expect(result[0].category, 'Hospital');
      expect(result[0].phone, '+63 2 1111');
      expect(result[0].address, 'Rizal St, Manila');

      expect(result[1].name, 'Unnamed facility');
      expect(result[1].category, 'Urology');
      expect(result[1].phone, '+63 2 2222');
      expect(result[1].address, isNull);

      expect(result[2].name, 'Unnamed facility');
      expect(result[2].category, 'Clinic');
    });
  });

  group('filtering', () {
    test('drops elements without coordinates', () async {
      final client = _client(
        (_) => _elements([
          _node(1, null, null),
          _node(2, 10, null),
          _node(3, null, 20),
          {'type': 'way', 'id': 4, 'tags': <String, dynamic>{}},
          _node(5, 10, 20),
        ]),
      );

      final result = await client.findNearby(lat: 10, lon: 20);

      expect(result.map((f) => f.id), ['node/5']);
    });

    test(
      'drops elements whose lat or lon is exactly 0 (known quirk)',
      () async {
        final client = _client(
          (_) => _elements([
            _node(1, 0, 20),
            _node(2, 10, 0),
            _node(3, 0, 0),
            _node(4, 10, 20),
          ]),
        );

        final result = await client.findNearby(lat: 10, lon: 20);

        expect(result.map((f) => f.id), ['node/4']);
      },
    );
  });

  group('sorting', () {
    test('orders nearest first by squared-degree distance', () async {
      final client = _client(
        (_) => _elements([
          _node(1, 10.3, 20),
          _node(2, 10.1, 20),
          _node(3, 10, 20.2),
          _node(4, 9.95, 20),
        ]),
      );

      final result = await client.findNearby(lat: 10, lon: 20);

      expect(result.map((f) => f.id), ['node/4', 'node/2', 'node/3', 'node/1']);
    });

    test('is degrees, not kilometres (known quirk)', () async {
      // At lat 60, 1 deg of longitude is ~55 km but 0.8 deg of latitude is
      // ~89 km. Squared degrees rank the farther one first.
      final client = _client(
        (_) => _elements([
          _node(1, 60, 11), // ~55 km away, 1.00 deg^2
          _node(2, 60.8, 10), // ~89 km away, 0.64 deg^2
        ]),
      );

      final result = await client.findNearby(lat: 60, lon: 10);

      expect(result.map((f) => f.id), ['node/2', 'node/1']);
    });
  });
}

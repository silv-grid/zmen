import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zmen_mobile/data/repositories/overpass_facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

http.Response _elements(List<Map<String, dynamic>> elements) =>
    _json({'elements': elements});

Map<String, dynamic> _node(
  int id,
  double lat,
  double lon, {
  String name = 'H',
  String type = 'node',
}) => {
  'type': type,
  'id': id,
  'lat': lat,
  'lon': lon,
  'tags': {'name': name, 'amenity': 'hospital'},
};

OverpassFacilityRepository _repo(
  FutureOr<http.Response> Function(http.Request) handler, {
  Duration timeout = const Duration(seconds: 55),
}) => OverpassFacilityRepository(
  httpClient: MockClient((r) async => handler(r)),
  timeout: timeout,
  // ELE-97: busy answers are retried in production; these tests check the
  // status mapping, so they ask for the first answer to be final.
  retryDelays: const [],
);

FacilityQuery _q({
  double lat = 14.599512,
  double lon = 120.984222,
  double radiusKm = 15,
}) => FacilityQuery(lat: lat, lon: lon, radiusKm: radiusKm);

Future<FacilityException> _failure(
  OverpassFacilityRepository repo, [
  FacilityQuery? query,
]) async {
  try {
    await repo.findNearby(query ?? _q());
  } on FacilityException catch (e) {
    return e;
  }
  fail('expected a FacilityException');
}

void main() {
  group('request', () {
    late http.Request captured;
    late String query;

    Future<void> run(FacilityQuery q) async {
      await _repo((r) {
        captured = r;
        query = r.bodyFields['data']!;
        return _elements([]);
      }).findNearby(q);
    }

    test('POSTs one form field "data" to the Overpass endpoint', () async {
      await run(_q());

      expect(captured.method, 'POST');
      expect(
        captured.url.toString(),
        'https://overpass-api.de/api/interpreter',
      );
      expect(captured.bodyFields.keys, ['data']);
    });

    test(
      'sends the app User-Agent (Overpass answers 406 to the Dart default)',
      () async {
        await run(_q());

        expect(
          captured.headers['user-agent'],
          startsWith('health.zmen.zmen_mobile'),
        );
      },
    );

    test('uses json output and a 50s server timeout', () async {
      await run(_q());

      expect(query, startsWith('[out:json][timeout:50];'));
    });

    test('asks the server for 500 elements with center', () async {
      await run(_q());

      expect(query, contains('out center 500;'));
    });

    for (final type in ['hospital', 'clinic', 'doctors']) {
      test('matches amenity=$type', () async {
        await run(_q());

        expect(query, contains('["amenity"~"^(hospital|clinic|doctors)\$"]'));
        expect(query, contains(type));
      });
    }

    test('matches healthcare=hospital, clinic and doctor', () async {
      await run(_q());

      expect(query, contains('["healthcare"~"^(hospital|clinic|doctor)\$"]'));
    });

    test('searches nodes, ways and relations with around', () async {
      await run(_q());

      expect(query, contains('nwr["amenity"~"^(hospital|clinic|doctors)\$"]'));
      expect(
        query,
        contains('nwr["healthcare"~"^(hospital|clinic|doctor)\$"]'),
      );
      expect('(around:'.allMatches(query), hasLength(2));
    });

    test('default radius is 15000 m as an integer', () async {
      await run(_q());

      expect('around:15000,'.allMatches(query), hasLength(2));
    });

    test('radius is converted from km to m', () async {
      await run(_q(radiusKm: 50));
      expect('around:50000,'.allMatches(query), hasLength(2));

      await run(_q(radiusKm: 2.5));
      expect('around:2500,'.allMatches(query), hasLength(2));
    });

    test('coordinates are rounded to 3 decimals before sending', () async {
      await run(_q(lat: 14.599512, lon: 120.984222));

      expect(query, contains('around:15000,14.600,120.984'));
      expect(query, isNot(contains('14.599512')));
      expect(query, isNot(contains('120.984222')));
    });
  });

  group('query validation', () {
    test('rejects out-of-range values with ArgumentError', () {
      expect(() => _q(lat: 90.1), throwsArgumentError);
      expect(() => _q(lat: -90.1), throwsArgumentError);
      expect(() => _q(lon: 180.1), throwsArgumentError);
      expect(() => _q(lon: -180.1), throwsArgumentError);
      expect(() => _q(radiusKm: 0), throwsArgumentError);
      expect(() => _q(radiusKm: -1), throwsArgumentError);
      expect(() => _q(radiusKm: 50.1), throwsArgumentError);
      expect(() => _q(lat: double.nan), throwsArgumentError);
    });

    test('accepts the boundaries and defaults to 15 km', () {
      expect(() => _q(lat: 90, lon: 180, radiusKm: 50), returnsNormally);
      expect(() => _q(lat: -90, lon: -180), returnsNormally);
      expect(FacilityQuery(lat: 0, lon: 0).radiusKm, 15);
    });
  });

  group('results', () {
    test('empty elements return []', () async {
      expect(await _repo((_) => _elements([])).findNearby(_q()), isEmpty);
    });

    test('sorts by true distance in km, not squared degrees', () async {
      // At lat 60, 1 deg of longitude is ~55 km, 0.8 deg of latitude ~89 km.
      final result = await _repo(
        (_) => _elements([_node(2, 60.8, 10), _node(1, 60, 11)]),
      ).findNearby(_q(lat: 60, lon: 10));

      expect(result.map((f) => f.id), ['node/1', 'node/2']);
    });

    test('sorts ascending by distance', () async {
      final result = await _repo(
        (_) => _elements([
          _node(1, 10.3, 20),
          _node(2, 10.1, 20),
          _node(3, 9.95, 20),
        ]),
      ).findNearby(_q(lat: 10, lon: 20));

      expect(result.map((f) => f.id), ['node/3', 'node/2', 'node/1']);
      expect(result.first.distanceKm, lessThan(result.last.distanceKm));
    });

    test('ties are broken by name, then by id', () async {
      final result = await _repo(
        (_) => _elements([
          _node(5, 10.1, 20, name: 'B'),
          _node(9, 10.1, 20, name: 'A'),
          _node(3, 10.1, 20, name: 'A'),
        ]),
      ).findNearby(_q(lat: 10, lon: 20));

      expect(result.map((f) => f.id), ['node/3', 'node/9', 'node/5']);
    });

    test('caps at 100 and keeps the nearest', () async {
      final elements = [
        for (var i = 1; i <= 150; i++) _node(i, 10 + i * 0.001, 20),
      ]..shuffle();
      final result = await _repo(
        (_) => _elements(elements),
      ).findNearby(_q(lat: 10, lon: 20));

      expect(result, hasLength(100));
      expect(result.first.id, 'node/1');
      expect(result.last.id, 'node/100');
    });

    test('exactly 100 elements are all kept', () async {
      final result = await _repo(
        (_) => _elements([
          for (var i = 1; i <= 100; i++) _node(i, 10 + i * 0.001, 20),
        ]),
      ).findNearby(_q(lat: 10, lon: 20));

      expect(result, hasLength(100));
    });

    test('duplicate ids are returned once', () async {
      final result = await _repo(
        (_) => _elements([_node(1, 10.1, 20), _node(1, 10.1, 20)]),
      ).findNearby(_q(lat: 10, lon: 20));

      expect(result, hasLength(1));
    });

    test('a node and a way with the same number are distinct', () async {
      final result = await _repo(
        (_) => _elements([_node(1, 10.1, 20), _node(1, 10.2, 20, type: 'way')]),
      ).findNearby(_q(lat: 10, lon: 20));

      expect(result.map((f) => f.id), ['node/1', 'way/1']);
    });

    test('distance uses the raw query coordinates, not the rounded', () async {
      final result = await _repo(
        (_) => _elements([_node(1, 14.599512, 120.984222)]),
      ).findNearby(_q(lat: 14.599512, lon: 120.984222));

      expect(result.single.distanceKm, 0);
    });

    test('keeps lat or lon exactly 0', () async {
      final result = await _repo(
        (_) => _elements([_node(1, 0, 0)]),
      ).findNearby(_q(lat: 0, lon: 0));

      expect(result, hasLength(1));
    });

    test('drops unnamed and non-facility elements', () async {
      final result = await _repo(
        (_) => _elements([
          _node(1, 10, 20, name: ' '),
          {
            'type': 'node',
            'id': 2,
            'lat': 10,
            'lon': 20,
            'tags': {'name': 'Pharmacy', 'amenity': 'pharmacy'},
          },
          _node(3, 10, 20),
        ]),
      ).findNearby(_q(lat: 10, lon: 20));

      expect(result.map((f) => f.id), ['node/3']);
    });

    test('malformed entries inside elements are skipped', () async {
      final result = await _repo(
        (_) => _json({
          'elements': ['x', 5, null, _node(1, 10, 20)],
        }),
      ).findNearby(_q(lat: 10, lon: 20));

      expect(result.map((f) => f.id), ['node/1']);
    });
  });

  group('errors', () {
    final cases =
        <
          String,
          (FacilityErrorKind, FutureOr<http.Response> Function(http.Request))
        >{
          'SocketException': (
            FacilityErrorKind.network,
            (_) => throw const SocketException('down'),
          ),
          'ClientException': (
            FacilityErrorKind.network,
            (_) => throw http.ClientException('down'),
          ),
          'HandshakeException': (
            FacilityErrorKind.network,
            (_) => throw const HandshakeException('tls'),
          ),
          'HTTP 429': (FacilityErrorKind.rateLimited, (_) => _json({}, 429)),
          'HTTP 504': (FacilityErrorKind.rateLimited, (_) => _json({}, 504)),
          'HTTP 500': (FacilityErrorKind.serverError, (_) => _json({}, 500)),
          'HTTP 502': (FacilityErrorKind.serverError, (_) => _json({}, 502)),
          'HTTP 503': (FacilityErrorKind.serverError, (_) => _json({}, 503)),
          'HTTP 400': (FacilityErrorKind.badResponse, (_) => _json({}, 400)),
          'HTTP 204': (FacilityErrorKind.badResponse, (_) => _json({}, 204)),
          'HTTP 302': (FacilityErrorKind.badResponse, (_) => _json({}, 302)),
          'invalid JSON': (
            FacilityErrorKind.badResponse,
            (_) => http.Response('<html>', 200),
          ),
          'body is a list': (FacilityErrorKind.badResponse, (_) => _json([])),
          'no elements key': (FacilityErrorKind.badResponse, (_) => _json({})),
          'elements is not a list': (
            FacilityErrorKind.badResponse,
            (_) => _json({'elements': 'x'}),
          ),
        };

    cases.forEach((name, c) {
      test('$name -> ${c.$1.name}', () async {
        final e = await _failure(_repo(c.$2));
        expect(e.kind, c.$1);
      });
    });

    test('a hung request -> timeout', () async {
      final repo = _repo(
        (_) => Completer<http.Response>().future,
        timeout: const Duration(milliseconds: 20),
      );

      expect((await _failure(repo)).kind, FacilityErrorKind.timeout);
    });

    for (final status in [204, 302, 400, 404]) {
      test('HTTP $status with a valid body is still badResponse', () async {
        final repo = _repo(
          (_) => _json({
            'elements': [_node(1, 10, 20)],
          }, status),
        );

        expect((await _failure(repo)).kind, FacilityErrorKind.badResponse);
      });
    }

    testWidgets('the default timeout is 55 seconds', (tester) async {
      final repo = OverpassFacilityRepository(
        httpClient: MockClient((_) => Completer<http.Response>().future),
      );
      Object? error;
      repo
          .findNearby(_q())
          .then(
            (_) {},
            onError: (Object e) {
              error = e;
            },
          );

      await tester.pump(const Duration(seconds: 54));
      expect(error, isNull);
      await tester.pump(const Duration(seconds: 1));
      expect(
        error,
        isA<FacilityException>().having(
          (e) => e.kind,
          'kind',
          FacilityErrorKind.timeout,
        ),
      );
    });

    test('TimeoutException from the client -> timeout', () async {
      final repo = _repo((_) => throw TimeoutException('slow'));

      expect((await _failure(repo)).kind, FacilityErrorKind.timeout);
    });

    test('an unknown transport Exception is wrapped as network', () async {
      final repo = _repo((_) => throw const FormatException('weird'));

      expect((await _failure(repo)).kind, FacilityErrorKind.network);
    });

    test('a programming Error is not disguised as a failure kind', () async {
      final repo = _repo((_) => throw StateError('boom'));

      await expectLater(repo.findNearby(_q()), throwsStateError);
    });

    group('200 with a runtime error remark', () {
      Map<String, dynamic> withRemark(String remark, [List? elements]) => {
        'remark': remark,
        'elements': elements ?? [_node(1, 10, 20)],
      };

      test(
        'mentioning a timeout -> timeout, partial list not returned',
        () async {
          final repo = _repo(
            (_) => _json(
              withRemark(
                'runtime error: Query timed out in "query" at line 3 after 26 seconds.',
              ),
            ),
          );

          expect((await _failure(repo)).kind, FacilityErrorKind.timeout);
        },
      );

      test('otherwise -> serverError, partial list not returned', () async {
        final repo = _repo(
          (_) => _json(
            withRemark('runtime error: Query ran out of memory in "query".'),
          ),
        );

        expect((await _failure(repo)).kind, FacilityErrorKind.serverError);
      });

      test('is matched case-insensitively', () async {
        final repo = _repo(
          (_) => _json(withRemark('Runtime Error: Query Timed Out')),
        );

        expect((await _failure(repo)).kind, FacilityErrorKind.timeout);
      });

      test('with empty elements is still an error', () async {
        final repo = _repo(
          (_) => _json(withRemark('runtime error: Query timed out', [])),
        );

        expect((await _failure(repo)).kind, FacilityErrorKind.timeout);
      });

      test('a remark that is not a runtime error is ignored', () async {
        final result = await _repo(
          (_) => _json(withRemark('Please note: data is cached.')),
        ).findNearby(_q(lat: 10, lon: 20));

        expect(result, hasLength(1));
      });
    });

    test('messages never contain coordinates or the response body', () async {
      final handlers = <FutureOr<http.Response> Function(http.Request)>[
        (_) => throw const SocketException('14.599512,120.984222'),
        (_) => throw http.ClientException('14.600 120.984'),
        (_) => throw TimeoutException('14.599512'),
        (_) => http.Response('SECRET-BODY 14.600', 429),
        (_) => http.Response('SECRET-BODY 14.600', 500),
        (_) => http.Response('SECRET-BODY 14.600', 400),
        (_) => http.Response('SECRET-BODY 14.600', 200),
        (_) => _json({
          'elements': [],
          'remark': 'runtime error: SECRET-BODY 14.600 timed out',
        }),
      ];
      for (final h in handlers) {
        final text = (await _failure(_repo(h))).toString();
        expect(text, isNot(contains('14.599512')));
        expect(text, isNot(contains('120.984')));
        expect(text, isNot(contains('14.600')));
        expect(text, isNot(contains('SECRET-BODY')));
      }
    });
  });

  // ELE-47: edge cases.
  group('query validation edge cases (ELE-47)', () {
    test('NaN and infinite values are rejected', () {
      expect(() => _q(lon: double.nan), throwsArgumentError);
      expect(() => _q(radiusKm: double.nan), throwsArgumentError);
      expect(() => _q(lat: double.infinity), throwsArgumentError);
      expect(() => _q(lat: double.negativeInfinity), throwsArgumentError);
      expect(() => _q(lon: double.infinity), throwsArgumentError);
      expect(() => _q(lon: double.negativeInfinity), throwsArgumentError);
      expect(() => _q(radiusKm: double.infinity), throwsArgumentError);
    });
  });

  group('cap and empty edge cases (ELE-47)', () {
    test('101 elements return 100 and drop the farthest', () async {
      final result = await _repo(
        (_) => _elements([
          for (var i = 1; i <= 101; i++) _node(i, 10 + i * 0.001, 20),
        ]),
      ).findNearby(_q(lat: 10, lon: 20));

      expect(result, hasLength(100));
      expect(result.map((f) => f.id), isNot(contains('node/101')));
    });

    test('the server limit of 500 elements is capped at 100', () async {
      final result = await _repo(
        (_) => _elements([
          for (var i = 1; i <= 500; i++) _node(i, 10 + i * 0.0001, 20),
        ]),
      ).findNearby(_q(lat: 10, lon: 20));

      expect(result, hasLength(100));
      expect(result.first.id, 'node/1');
      expect(result.last.id, 'node/100');
    });

    test('150 equidistant elements: the cap keeps the first by name', () async {
      // Same name for all, so the tie-break is the id. All ids have 3 digits,
      // so string and numeric order agree.
      final elements = [for (var i = 100; i < 250; i++) _node(i, 10.1, 20)]
        ..shuffle();
      final result = await _repo(
        (_) => _elements(elements),
      ).findNearby(_q(lat: 10, lon: 20));

      expect(result, hasLength(100));
      expect(result.first.id, 'node/100');
      expect(result.last.id, 'node/199');
    });

    test('the cap is applied after dropping unusable elements', () async {
      final result = await _repo(
        (_) => _elements([
          for (var i = 1; i <= 90; i++) _node(i, 10 + i * 0.001, 20),
          for (var i = 91; i <= 130; i++)
            _node(i, 10 + i * 0.0001, 20, name: ' '),
        ]),
      ).findNearby(_q(lat: 10, lon: 20));

      // 130 raw elements exceed the cap, but only 90 are usable.
      expect(result, hasLength(90));
      expect(result.map((f) => f.name).toSet(), {'H'});
    });

    test('the cap is applied after removing duplicate ids', () async {
      final result = await _repo(
        (_) => _elements([
          for (var i = 1; i <= 95; i++) _node(i, 10 + i * 0.001, 20),
          for (var i = 1; i <= 10; i++) _node(i, 10 + i * 0.001, 20),
        ]),
      ).findNearby(_q(lat: 10, lon: 20));

      expect(result, hasLength(95));
    });

    test('only non-facility elements give an empty list', () async {
      final result = await _repo(
        (_) => _elements([
          {
            'type': 'node',
            'id': 1,
            'lat': 10,
            'lon': 20,
            'tags': {'name': 'Pharmacy', 'amenity': 'pharmacy'},
          },
          _node(2, 10, 20, name: ''),
        ]),
      ).findNearby(_q(lat: 10, lon: 20));

      expect(result, isEmpty);
    });

    test('0 results is a normal return, not an exception', () async {
      await expectLater(
        _repo((_) => _elements([])).findNearby(_q()),
        completion(isEmpty),
      );
    });
  });

  group('antimeridian sorting (ELE-47)', () {
    test('a facility across the 180th meridian sorts as near', () async {
      final result = await _repo(
        (_) => _elements([_node(1, 0, 178.9), _node(2, 0, -179.9)]),
      ).findNearby(_q(lat: 0, lon: 179.9));

      // node/2 is 0.2 deg away, node/1 is 1.0 deg away.
      expect(result.map((f) => f.id), ['node/2', 'node/1']);
      expect(result.first.distanceKm, closeTo(22.2, 0.3));
    });
  });

  group('error edge cases (ELE-47)', () {
    final cases =
        <
          String,
          (FacilityErrorKind, FutureOr<http.Response> Function(http.Request))
        >{
          'HTTP 505': (FacilityErrorKind.serverError, (_) => _json({}, 505)),
          'HTTP 599': (FacilityErrorKind.serverError, (_) => _json({}, 599)),
          'HTTP 600': (FacilityErrorKind.badResponse, (_) => _json({}, 600)),
          'HTTP 499': (FacilityErrorKind.badResponse, (_) => _json({}, 499)),
          'elements is null': (
            FacilityErrorKind.badResponse,
            (_) => _json({'elements': null}),
          ),
          'elements is an object': (
            FacilityErrorKind.badResponse,
            (_) => _json({'elements': <String, dynamic>{}}),
          ),
          'JSON null body': (
            FacilityErrorKind.badResponse,
            (_) => http.Response('null', 200),
          ),
          'JSON string body': (
            FacilityErrorKind.badResponse,
            (_) => http.Response('"ok"', 200),
          ),
          'empty body': (
            FacilityErrorKind.badResponse,
            (_) => http.Response('', 200),
          ),
        };

    cases.forEach((name, c) {
      test('$name -> ${c.$1.name}', () async {
        expect((await _failure(_repo(c.$2))).kind, c.$1);
      });
    });

    test('every kind surfaces as FacilityException with a message', () async {
      final byKind =
          <FacilityErrorKind, FutureOr<http.Response> Function(http.Request)>{
            FacilityErrorKind.network: (_) => throw const SocketException('x'),
            FacilityErrorKind.timeout: (_) => throw TimeoutException('x'),
            FacilityErrorKind.rateLimited: (_) => _json({}, 429),
            FacilityErrorKind.serverError: (_) => _json({}, 500),
            FacilityErrorKind.badResponse: (_) => _json({}, 400),
          };
      expect(byKind.keys.toSet(), FacilityErrorKind.values.toSet());
      for (final entry in byKind.entries) {
        final e = await _failure(_repo(entry.value));
        expect(e.kind, entry.key);
        expect(e.message, isNotEmpty);
        expect(e.toString(), contains(entry.key.name));
      }
    });
  });
}

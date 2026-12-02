import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zmen_mobile/data/repositories/overpass_facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';

http.Response _busy([int status = 504, Map<String, String>? headers]) =>
    http.Response('{}', status, headers: headers ?? const {});

http.Response _ok([String name = 'H']) => http.Response(
  jsonEncode({
    'elements': [
      {
        'type': 'node',
        'id': 1,
        'lat': 14.6,
        'lon': 120.98,
        'tags': {'name': name, 'amenity': 'hospital'},
      },
    ],
  }),
  200,
);

FacilityQuery _q({
  double lat = 14.599512,
  double lon = 120.984222,
  double radiusKm = 15,
}) => FacilityQuery(lat: lat, lon: lon, radiusKm: radiusKm);

void main() {
  late int calls;
  late List<Duration> delays;
  late DateTime clock;
  late Future<http.Response> Function(int call) answer;

  OverpassFacilityRepository repo({
    List<Duration> retryDelays = const [Duration.zero, Duration.zero],
    Duration totalLimit = const Duration(seconds: 60),
  }) => OverpassFacilityRepository(
    httpClient: MockClient((_) {
      calls++;
      return answer(calls);
    }),
    retryDelays: retryDelays,
    totalLimit: totalLimit,
    now: () => clock,
  );

  setUp(() {
    calls = 0;
    delays = [];
    clock = DateTime(2026, 10, 14, 12);
    answer = (_) async => _ok();
  });

  group('sharing identical work', () {
    test('two concurrent identical queries make one HTTP call', () async {
      final completer = Completer<http.Response>();
      answer = (_) => completer.future;
      final r = repo();
      final a = r.findNearby(_q());
      final b = r.findNearby(_q());
      completer.complete(_ok());
      expect((await a).single.name, 'H');
      expect((await b).single.name, 'H');
      expect(calls, 1);
    });

    test('a center that differs past 3 decimals shares the request', () async {
      final r = repo();
      await r.findNearby(_q(lat: 14.599512));
      await r.findNearby(_q(lat: 14.599600));
      expect(calls, 1);
    });

    test('a different radius or center makes separate calls', () async {
      final r = repo();
      await r.findNearby(_q());
      await r.findNearby(_q(radiusKm: 20));
      await r.findNearby(_q(lat: 14.7));
      await r.findNearby(_q(lon: 121.1));
      expect(calls, 4);
    });

    test('callers get their own list', () async {
      final r = repo();
      final a = await r.findNearby(_q());
      a.clear();
      expect(await r.findNearby(_q()), hasLength(1));
    });
  });

  group('cache', () {
    test('a result within the TTL makes no call', () async {
      final r = repo();
      await r.findNearby(_q());
      clock = clock.add(const Duration(minutes: 4, seconds: 59));
      expect(await r.findNearby(_q()), hasLength(1));
      expect(calls, 1);
    });

    test('after the TTL it fetches again', () async {
      final r = repo();
      await r.findNearby(_q());
      clock = clock.add(const Duration(minutes: 5));
      await r.findNearby(_q());
      expect(calls, 2);
    });

    test('errors are not cached', () async {
      answer = (_) async => _busy(500);
      final r = repo();
      await expectLater(r.findNearby(_q()), throwsA(isA<FacilityException>()));
      answer = (_) async => _ok();
      expect(await r.findNearby(_q()), hasLength(1));
      expect(calls, 2);
    });

    test('a retry after a busy failure issues new requests', () async {
      answer = (_) async => _busy();
      final r = repo();
      await expectLater(r.findNearby(_q()), throwsA(isA<FacilityException>()));
      expect(calls, 3);
      answer = (_) async => _ok();
      expect(await r.findNearby(_q()), hasLength(1));
      expect(calls, 4);
    });

    test(
      'concurrent callers share a failure, the next call re-requests',
      () async {
        answer = (_) async => _busy(500);
        final r = repo();
        final a = r.findNearby(_q());
        final b = r.findNearby(_q());
        await expectLater(a, throwsA(isA<FacilityException>()));
        await expectLater(b, throwsA(isA<FacilityException>()));
        expect(calls, 1);
        await expectLater(
          r.findNearby(_q()),
          throwsA(isA<FacilityException>()),
        );
        expect(calls, 2);
      },
    );
  });

  group('retry', () {
    test('504 then 200 returns results after one retry', () async {
      answer = (n) async => n == 1 ? _busy() : _ok();
      expect(await repo().findNearby(_q()), hasLength(1));
      expect(calls, 2);
    });

    test('429 then 504 then 200 succeeds on the last retry', () async {
      answer = (n) async => n == 1 ? _busy(429) : (n == 2 ? _busy() : _ok());
      expect(await repo().findNearby(_q()), hasLength(1));
      expect(calls, 3);
    });

    test('3 x 504 surfaces rateLimited after the retries', () async {
      answer = (_) async => _busy();
      await expectLater(
        repo().findNearby(_q()),
        throwsA(
          isA<FacilityException>().having(
            (e) => e.kind,
            'kind',
            FacilityErrorKind.rateLimited,
          ),
        ),
      );
      expect(calls, 3);
    });

    test('waits the configured delay before each retry', () async {
      final stopwatch = Stopwatch()..start();
      final r = OverpassFacilityRepository(
        httpClient: MockClient((_) async {
          calls++;
          delays.add(stopwatch.elapsed);
          return _busy();
        }),
        retryDelays: const [
          Duration(milliseconds: 40),
          Duration(milliseconds: 80),
        ],
      );
      await expectLater(r.findNearby(_q()), throwsA(isA<FacilityException>()));
      expect(calls, 3);
      expect(
        delays[1] - delays[0],
        greaterThanOrEqualTo(const Duration(milliseconds: 40)),
      );
      expect(
        delays[2] - delays[1],
        greaterThanOrEqualTo(const Duration(milliseconds: 80)),
      );
    });

    test('Retry-After is honored but capped', () async {
      // The 1 s hint is longer than the 10 ms configured delay.
      final stamps = <Duration>[];
      final stopwatch = Stopwatch()..start();
      final r = OverpassFacilityRepository(
        httpClient: MockClient((_) async {
          stamps.add(stopwatch.elapsed);
          return stamps.length == 1 ? _busy(429, {'retry-after': '1'}) : _ok();
        }),
        retryDelays: const [Duration(milliseconds: 10)],
      );
      await r.findNearby(_q());
      expect(
        stamps[1] - stamps[0],
        greaterThanOrEqualTo(const Duration(seconds: 1)),
      );
    });

    test('other statuses and failures are not retried', () async {
      for (final status in [500, 502, 400]) {
        calls = 0;
        answer = (_) async => _busy(status);
        await expectLater(
          repo().findNearby(_q()),
          throwsA(isA<FacilityException>()),
        );
        expect(calls, 1, reason: 'status $status');
      }
      calls = 0;
      answer = (_) async => throw TimeoutException('x');
      await expectLater(
        repo().findNearby(_q()),
        throwsA(isA<FacilityException>()),
      );
      expect(calls, 1);
    });

    test('the total limit stops further retries', () async {
      answer = (_) async {
        clock = clock.add(const Duration(seconds: 56));
        return _busy();
      };
      await expectLater(
        repo().findNearby(_q()),
        throwsA(isA<FacilityException>()),
      );
      expect(calls, 1);
    });
  });
}

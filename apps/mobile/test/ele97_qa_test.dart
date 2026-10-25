import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zmen_mobile/data/repositories/overpass_facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';

// ELE-97 QA: Overpass facility repository cache, in-flight sharing, retry.

http.Response _status(int status, [Map<String, String>? headers]) =>
    http.Response('{}', status, headers: headers ?? const {});

http.Response _ok([int count = 2]) => http.Response(
  jsonEncode({
    'elements': [
      for (var i = 1; i <= count; i++)
        {
          'type': 'node',
          'id': i,
          'lat': 14.6 + i * 0.001,
          'lon': 120.98,
          'tags': {'name': 'H$i', 'amenity': 'hospital'},
        },
    ],
  }),
  200,
);

FacilityQuery _q({double lat = 14.6, double lon = 120.98}) =>
    FacilityQuery(lat: lat, lon: lon);

Matcher _kind(FacilityErrorKind kind) =>
    isA<FacilityException>().having((e) => e.kind, 'kind', kind);

/// A client whose `send` is not async, so a failure is thrown synchronously
/// from `post` before any Future exists.
class _SyncThrowingClient extends http.BaseClient {
  _SyncThrowingClient(this.failure);

  Object? failure;
  int calls = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    calls++;
    final f = failure;
    if (f != null) throw f;
    return Future.value(
      http.StreamedResponse(Stream.value(utf8.encode(_ok().body)), 200),
    );
  }
}

void main() {
  late int calls;
  late DateTime clock;
  late FutureOr<http.Response> Function(int call) answer;

  OverpassFacilityRepository repo({
    List<Duration> retryDelays = const [Duration.zero, Duration.zero],
  }) => OverpassFacilityRepository(
    httpClient: MockClient((_) async {
      calls++;
      return answer(calls);
    }),
    retryDelays: retryDelays,
    now: () => clock,
  );

  setUp(() {
    calls = 0;
    clock = DateTime(2026, 10, 14, 12);
    answer = (_) => _ok();
  });

  group('error paths leave no stale in-flight entry', () {
    test(
      'a synchronously thrown Exception is network, next call retries',
      () async {
        final client = _SyncThrowingClient(Exception('sync'));
        final r = OverpassFacilityRepository(
          httpClient: client,
          retryDelays: const [],
        );
        await expectLater(
          r.findNearby(_q()),
          throwsA(_kind(FacilityErrorKind.network)),
        );
        expect(client.calls, 1);
        client.failure = null;
        expect(await r.findNearby(_q()), hasLength(2));
        expect(client.calls, 2);
      },
    );

    test(
      'a synchronously thrown Error propagates and does not wedge',
      () async {
        final client = _SyncThrowingClient(StateError('boom'));
        final r = OverpassFacilityRepository(
          httpClient: client,
          retryDelays: const [],
        );
        await expectLater(r.findNearby(_q()), throwsStateError);
        client.failure = null;
        expect(await r.findNearby(_q()), hasLength(2));
        expect(client.calls, 2);
      },
    );

    test(
      'a failure is not cached for a concurrent-then-sequential pair',
      () async {
        answer = (n) => n == 1 ? _status(500) : _ok();
        final r = repo();
        final a = r.findNearby(_q());
        final b = r.findNearby(_q());
        await expectLater(a, throwsA(_kind(FacilityErrorKind.serverError)));
        await expectLater(b, throwsA(_kind(FacilityErrorKind.serverError)));
        expect(calls, 1);
        expect(await r.findNearby(_q()), hasLength(2));
        expect(calls, 2);
      },
    );

    test('a 200 with a bad body is not cached', () async {
      answer = (n) => n == 1 ? http.Response('<html>', 200) : _ok();
      final r = repo();
      await expectLater(
        r.findNearby(_q()),
        throwsA(_kind(FacilityErrorKind.badResponse)),
      );
      expect(await r.findNearby(_q()), hasLength(2));
      expect(calls, 2);
    });

    test('a timeout is not cached and not retried', () async {
      final r = OverpassFacilityRepository(
        httpClient: MockClient((_) {
          calls++;
          return calls == 1
              ? Completer<http.Response>().future
              : Future.value(_ok());
        }),
        timeout: const Duration(milliseconds: 20),
        retryDelays: const [Duration.zero, Duration.zero],
      );
      await expectLater(
        r.findNearby(_q()),
        throwsA(_kind(FacilityErrorKind.timeout)),
      );
      expect(calls, 1);
      expect(await r.findNearby(_q()), hasLength(2));
      expect(calls, 2);
    });
  });

  group('retry classification', () {
    test('504 then 500 surfaces serverError, not rateLimited', () async {
      answer = (n) => n == 1 ? _status(504) : _status(500);
      await expectLater(
        repo().findNearby(_q()),
        throwsA(_kind(FacilityErrorKind.serverError)),
      );
      expect(calls, 2);
    });

    test('429 then 400 surfaces badResponse', () async {
      answer = (n) => n == 1 ? _status(429) : _status(400);
      await expectLater(
        repo().findNearby(_q()),
        throwsA(_kind(FacilityErrorKind.badResponse)),
      );
      expect(calls, 2);
    });

    test('504 then a transport error surfaces network', () async {
      answer = (n) => n == 1 ? _status(504) : throw Exception('socket');
      await expectLater(
        repo().findNearby(_q()),
        throwsA(_kind(FacilityErrorKind.network)),
      );
      expect(calls, 2);
    });

    test('504, 504, 500 surfaces serverError after exactly 3 calls', () async {
      answer = (n) => n < 3 ? _status(504) : _status(500);
      await expectLater(
        repo().findNearby(_q()),
        throwsA(_kind(FacilityErrorKind.serverError)),
      );
      expect(calls, 3);
    });

    test(
      'with no retry delays a single 429 and 504 map to rateLimited',
      () async {
        for (final status in [429, 504]) {
          calls = 0;
          answer = (_) => _status(status);
          await expectLater(
            repo(retryDelays: const []).findNearby(_q()),
            throwsA(_kind(FacilityErrorKind.rateLimited)),
          );
          expect(calls, 1, reason: 'status $status');
        }
      },
    );

    test('a negative or junk Retry-After does not break the retry', () async {
      for (final hint in ['-5', 'soon', '']) {
        calls = 0;
        answer = (n) => n == 1 ? _status(429, {'retry-after': hint}) : _ok();
        expect(await repo().findNearby(_q()), hasLength(2), reason: hint);
        expect(calls, 2);
      }
    });
  });

  group('copies', () {
    test('mutating a cached copy does not change the next result', () async {
      final r = repo();
      final first = await r.findNearby(_q());
      first.clear();
      final second = await r.findNearby(_q());
      expect(second, hasLength(2));
      second.removeAt(0);
      expect(await r.findNearby(_q()), hasLength(2));
      expect(calls, 1);
    });

    test('concurrent callers each get a distinct list', () async {
      final completer = Completer<http.Response>();
      answer = (_) => completer.future;
      final r = repo();
      final a = r.findNearby(_q());
      final b = r.findNearby(_q());
      completer.complete(_ok());
      final la = await a;
      final lb = await b;
      expect(identical(la, lb), isFalse);
      la.clear();
      expect(lb, hasLength(2));
      expect(await r.findNearby(_q()), hasLength(2));
      expect(calls, 1);
    });

    test('a cached result keeps the contract sort and distances', () async {
      final r = repo();
      final fresh = await r.findNearby(_q());
      final cached = await r.findNearby(_q());
      expect(cached.map((f) => f.id), fresh.map((f) => f.id));
      expect(cached.map((f) => f.distanceKm), fresh.map((f) => f.distanceKm));
      final distances = cached.map((f) => f.distanceKm).toList();
      expect(distances, [...distances]..sort());
    });
  });

  group('TTL boundary', () {
    test('1 microsecond before the TTL is still cached', () async {
      final r = repo();
      await r.findNearby(_q());
      clock = clock.add(
        const Duration(minutes: 5) - const Duration(microseconds: 1),
      );
      await r.findNearby(_q());
      expect(calls, 1);
    });

    test(
      'exactly the TTL refetches, and the refetch is cached again',
      () async {
        final r = repo();
        await r.findNearby(_q());
        clock = clock.add(const Duration(minutes: 5));
        await r.findNearby(_q());
        expect(calls, 2);
        await r.findNearby(_q());
        expect(calls, 2);
      },
    );

    test('a custom TTL is honored', () async {
      final r = OverpassFacilityRepository(
        httpClient: MockClient((_) async {
          calls++;
          return _ok();
        }),
        cacheTtl: const Duration(seconds: 10),
        now: () => clock,
      );
      await r.findNearby(_q());
      clock = clock.add(const Duration(seconds: 10));
      await r.findNearby(_q());
      expect(calls, 2);
    });

    test(
      'a failed refetch after expiry does not serve the stale entry',
      () async {
        final r = repo(retryDelays: const []);
        await r.findNearby(_q());
        clock = clock.add(const Duration(minutes: 6));
        answer = (_) => _status(500);
        await expectLater(
          r.findNearby(_q()),
          throwsA(_kind(FacilityErrorKind.serverError)),
        );
        await expectLater(
          r.findNearby(_q()),
          throwsA(_kind(FacilityErrorKind.serverError)),
        );
      },
    );

    test('a retried success is cached at its completion time', () async {
      answer = (n) {
        if (n == 1) {
          // 20 s + 55 s attempt <= 90 s budget, so the retry is still allowed.
          clock = clock.add(const Duration(seconds: 20));
          return _status(504);
        }
        return _ok();
      };
      final r = repo();
      await r.findNearby(_q());
      expect(calls, 2);
      // 20 s + 4:50 is past the TTL from the start, but 4:50 after completion.
      clock = clock.add(const Duration(minutes: 4, seconds: 50));
      await r.findNearby(_q());
      expect(calls, 2);
    });
  });

  group('no unbounded wait', () {
    // Virtual time: the handler answers after `latency` of fake time and the
    // injected clock follows a counter advanced in 1 s pump steps.
    Future<({int calls, int finishedAt, Object? error})> run(
      WidgetTester tester,
      List<int> latencies,
      Map<String, String>? headers,
    ) async {
      final base = DateTime(2026, 10, 14, 12);
      var elapsed = 0;
      var n = 0;
      final r = OverpassFacilityRepository(
        httpClient: MockClient((_) async {
          final latency = latencies[n++];
          await Future<void>.delayed(Duration(seconds: latency));
          return _status(504, headers);
        }),
        now: () => base.add(Duration(seconds: elapsed)),
      );
      Object? error;
      int? finishedAt;
      r
          .findNearby(_q())
          .then(
            (_) {},
            onError: (Object e) {
              error = e;
              finishedAt = elapsed;
            },
          );
      for (var i = 0; i < 200 && finishedAt == null; i++) {
        elapsed++;
        await tester.pump(const Duration(seconds: 1));
      }
      return (calls: n, finishedAt: finishedAt ?? -1, error: error);
    }

    testWidgets('default delays, fast 504s: 3 calls in about 7 s', (
      tester,
    ) async {
      final out = await run(tester, [0, 0, 0], null);
      expect(out.calls, 3);
      expect(out.error, _kind(FacilityErrorKind.rateLimited));
      expect(out.finishedAt, inInclusiveRange(7, 8));
    });

    testWidgets('slow busy answers: the third attempt is the last allowed', (
      tester,
    ) async {
      // 5 s, an 8 s Retry-After wait, a 14 s answer (27 s elapsed), an 8 s
      // wait: 27 + 8 + 55 = 90 s, exactly the budget, so the third attempt
      // starts at 35 s and its 5 s answer ends the run at 40 s.
      final out = await run(tester, [5, 14, 5], {'retry-after': '99'});
      expect(out.calls, 3);
      expect(out.error, _kind(FacilityErrorKind.rateLimited));
      expect(out.finishedAt, inInclusiveRange(39, 41));
      expect(out.finishedAt, lessThanOrEqualTo(90));
    });

    testWidgets('one second slower and the third attempt is not started', (
      tester,
    ) async {
      // The second answer lands at 28 s: 28 + 8 + 55 = 91 s > 90 s budget.
      final out = await run(tester, [5, 15, 5], {'retry-after': '99'});
      expect(out.calls, 2);
      expect(out.error, _kind(FacilityErrorKind.rateLimited));
      expect(out.finishedAt, lessThan(90));
    });

    testWidgets('a huge Retry-After is capped at 8 s', (tester) async {
      final out = await run(tester, [0, 0, 0], {'retry-after': '3600'});
      expect(out.calls, 3);
      // 8 s + 8 s with the cap, never an hour.
      expect(out.finishedAt, inInclusiveRange(16, 17));
    });
  });

  group('memory only', () {
    test('a new repository instance starts with an empty cache', () async {
      await repo().findNearby(_q());
      await repo().findNearby(_q());
      expect(calls, 2);
    });

    test('the source has no disk, Firestore or preferences access', () {
      final source = File(
        'lib/data/repositories/overpass_facility_repository.dart',
      ).readAsStringSync();
      for (final banned in [
        'dart:io',
        'cloud_firestore',
        'shared_preferences',
        'path_provider',
        'sqflite',
        'hive',
        'File(',
      ]) {
        expect(source.contains(banned), isFalse, reason: banned);
      }
    });

    test('exception messages carry no coordinates', () async {
      answer = (_) => _status(504);
      try {
        await repo().findNearby(_q(lat: 14.123456, lon: 120.654321));
        fail('expected a FacilityException');
      } on FacilityException catch (e) {
        expect(e.toString(), isNot(contains('14.1')));
        expect(e.toString(), isNot(contains('120.6')));
      }
    });
  });

  group('shared instance wiring', () {
    test('the production repository is built in one place', () {
      final app = File('lib/main.dart').readAsStringSync();
      final services = File(
        'lib/core/services/app_services.dart',
      ).readAsStringSync();
      expect(
        RegExp(r'createRealFacilityRepository\(\)').allMatches(app),
        hasLength(1),
      );
      expect(
        RegExp(r'OverpassFacilityRepository\(').allMatches(services),
        hasLength(1),
      );
      // The repository is a State field, so it survives rebuilds.
      expect(
        app,
        contains(
          'final FacilityRepository _facilityRepository =\n'
          '      AppServices.createRealFacilityRepository();',
        ),
      );
    });

    test('no page builds its own Overpass repository', () {
      final pages = [
        'lib/features/doctor/presentation/call_doctor_page.dart',
        'lib/features/doctor/presentation/find_hospital_page.dart',
        'lib/features/test/presentation/test_result_page.dart',
      ];
      for (final path in pages) {
        final text = File(path).readAsStringSync();
        expect(
          text.contains('OverpassFacilityRepository'),
          isFalse,
          reason: path,
        );
        expect(
          text.contains('AppServices.of(context).facilityRepository'),
          isTrue,
          reason: path,
        );
      }
    });
  });
}

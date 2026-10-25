import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zmen_mobile/data/repositories/overpass_facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';

// ELE-102: the public Overpass instance was measured answering after 28-42 s
// (2026-10-25), so a 30 s client timeout discarded answers that would arrive.

http.Response _ok() => http.Response(
  jsonEncode({
    'elements': [
      {
        'type': 'node',
        'id': 1,
        'lat': 14.6,
        'lon': 120.98,
        'tags': {'name': 'H', 'amenity': 'hospital'},
      },
    ],
  }),
  200,
);

final _query = FacilityQuery(lat: 14.5995, lon: 120.9842, radiusKm: 15);

void main() {
  testWidgets('an answer after 40 s is accepted', (tester) async {
    final repo = OverpassFacilityRepository(
      httpClient: MockClient((_) async {
        await Future<void>.delayed(const Duration(seconds: 40));
        return _ok();
      }),
    );
    List<Facility>? found;
    Object? error;
    repo
        .findNearby(_query)
        .then(
          (v) {
            found = v;
          },
          onError: (Object e) {
            error = e;
            return null;
          },
        );

    await tester.pump(const Duration(seconds: 41));

    expect(error, isNull);
    expect(found, isNotNull);
    expect(found!.single.name, 'H');
  });

  testWidgets('no answer -> timeout at 55 s, with no retry', (tester) async {
    var calls = 0;
    final repo = OverpassFacilityRepository(
      httpClient: MockClient((_) {
        calls++;
        return Completer<http.Response>().future;
      }),
    );
    Object? error;
    repo
        .findNearby(_query)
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
    await tester.pump(const Duration(seconds: 60));
    expect(calls, 1);
  });

  test('the query asks Overpass for a 50 s server timeout', () async {
    String? sent;
    final repo = OverpassFacilityRepository(
      httpClient: MockClient((request) async {
        sent = request.bodyFields['data'];
        return _ok();
      }),
    );
    await repo.findNearby(_query);

    expect(sent, startsWith('[out:json][timeout:50];'));
  });

  testWidgets('429 retries still fit a 90 s budget', (tester) async {
    var calls = 0;
    final repo = OverpassFacilityRepository(
      httpClient: MockClient((_) async {
        calls++;
        if (calls == 1) return http.Response('{}', 429);
        await Future<void>.delayed(const Duration(seconds: 40));
        return _ok();
      }),
    );
    List<Facility>? found;
    repo.findNearby(_query).then<void>((v) {
      found = v;
    }, onError: (Object _) {});

    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 41));

    expect(calls, 2);
    expect(found, isNotNull);
  });
}

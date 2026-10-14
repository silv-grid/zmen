import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zmen_mobile/data/repositories/overpass_facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';
import 'package:zmen_mobile/features/doctor/presentation/facility_map_card.dart';

const _expectedUa = 'health.zmen.zmen_mobile';

FacilityQuery _q({double lat = 14.599512, double lon = 120.984222}) =>
    FacilityQuery(lat: lat, lon: lon, radiusKm: 15);

http.Response _ok() => http.Response(jsonEncode({'elements': []}), 200);

void main() {
  group('ELE-86 Overpass User-Agent', () {
    test('every POST carries the app User-Agent (two different queries)',
        () async {
      final seen = <http.Request>[];
      final repo = OverpassFacilityRepository(
        httpClient: MockClient((r) async {
          seen.add(r);
          return _ok();
        }),
      );
      await repo.findNearby(_q());
      await repo.findNearby(_q(lat: 10.3157, lon: 123.8854));
      await repo.findNearby(_q(lat: 7.19, lon: 125.45));

      expect(seen, hasLength(3));
      expect(
        seen.map((r) => r.bodyFields['data']).toSet(),
        hasLength(3),
        reason: 'queries must differ',
      );
      for (final r in seen) {
        expect(r.method, 'POST');
        expect(r.headers['User-Agent'], startsWith(_expectedUa));
        expect(r.headers['User-Agent'], isNot(contains('dart:io')));
      }
    });

    test('the repository UA equals the tile layer package name', () {
      expect(OverpassFacilityRepository.userAgent, kTileUserAgentPackage);
      expect(OverpassFacilityRepository.userAgent, _expectedUa);
    });

    for (final status in [406, 429, 500, 504]) {
      test('header is still sent when the response is $status', () async {
        http.Request? seen;
        final repo = OverpassFacilityRepository(
          httpClient: MockClient((r) async {
            seen = r;
            return http.Response('nope', status);
          }),
        );
        await expectLater(
          repo.findNearby(_q()),
          throwsA(isA<FacilityException>()),
        );
        expect(seen, isNotNull);
        expect(seen!.headers['User-Agent'], startsWith(_expectedUa));
      });
    }

    test('a 406 maps to the badResponse kind', () async {
      final repo = OverpassFacilityRepository(
        httpClient: MockClient((r) async => http.Response('', 406)),
      );
      try {
        await repo.findNearby(_q());
        fail('expected a FacilityException');
      } on FacilityException catch (e) {
        expect(e.kind, FacilityErrorKind.badResponse);
      }
    });
  });
}

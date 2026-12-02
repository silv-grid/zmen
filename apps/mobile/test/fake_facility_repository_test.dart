import 'package:flutter_test/flutter_test.dart' hide matches;
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_relevance.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_repository.dart';

const _manilaLat = 14.5995;
const _manilaLon = 120.9842;

/// Radius wide enough to include every fixture from the Manila center.
FacilityQuery _all({double lat = _manilaLat, double lon = _manilaLon}) =>
    FacilityQuery(lat: lat, lon: lon, radiusKm: 50);

void main() {
  group('data mode', () {
    final repo = FakeFacilityRepository();

    test('implements FacilityRepository', () {
      expect(repo, isA<FacilityRepository>());
    });

    test('covers every type, every specialty and a missing phone', () async {
      final result = await repo.findNearby(_all());
      expect(result.map((f) => f.type).toSet(), FacilityType.values.toSet());
      expect(
        result.expand((f) => f.specialties).toSet(),
        Specialty.values.toSet(),
      );
      expect(result.any((f) => f.phone == null), isTrue);
      expect(result.any((f) => f.phone != null), isTrue);
    });

    test('has unique ids and non-empty names', () async {
      final result = await repo.findNearby(_all());
      expect(result.map((f) => f.id).toSet(), hasLength(result.length));
      expect(result.every((f) => f.name.trim().isNotEmpty), isTrue);
    });

    test('every filter chip has at least one match', () async {
      final result = await repo.findNearby(_all());
      for (final filter in FacilityFilter.values) {
        expect(
          result.where((f) => matches(f, filter)),
          isNotEmpty,
          reason: filter.name,
        );
      }
    });

    test('distance is computed from the query center', () async {
      final fromManila = await repo.findNearby(_all());
      final fromMakati = await repo.findNearby(_all(lat: 14.55, lon: 121.02));
      for (final f in fromManila) {
        expect(
          f.distanceKm,
          closeTo(haversineKm(_manilaLat, _manilaLon, f.lat, f.lon), 1e-9),
        );
      }
      final id = fromManila.first.id;
      expect(
        fromMakati.firstWhere((f) => f.id == id).distanceKm,
        isNot(fromManila.first.distanceKm),
      );
    });

    test('is sorted by distance, then name, then id', () async {
      final result = await repo.findNearby(_all());
      for (var i = 1; i < result.length; i++) {
        final a = result[i - 1];
        final b = result[i];
        final cmp = a.distanceKm.compareTo(b.distanceKm) != 0
            ? a.distanceKm.compareTo(b.distanceKm)
            : a.name.compareTo(b.name) != 0
            ? a.name.compareTo(b.name)
            : a.id.compareTo(b.id);
        expect(cmp, lessThan(0), reason: '${a.id} before ${b.id}');
      }
    });

    test('equal distance breaks the tie by name', () async {
      final result = await repo.findNearby(_all());
      final tied = result
          .where((f) => f.id == 'node/3001' || f.id == 'node/3002')
          .toList();
      expect(tied, hasLength(2));
      expect(tied[0].distanceKm, tied[1].distanceKm);
      expect(tied.map((f) => f.name), [
        "Sample Men's Health Clinic",
        'Sample Urology Clinic',
      ]);
      // The fixtures are stored in the opposite order, so sorting did the work.
      final stored = FakeFacilityRepository.fixtures
          .where((f) => f.id == 'node/3001' || f.id == 'node/3002')
          .map((f) => f.name)
          .toList();
      expect(stored, isNot(tied.map((f) => f.name).toList()));
    });

    test('same name and distance breaks the tie by id', () async {
      final result = await repo.findNearby(_all());
      final tied = result
          .where((f) => f.name == 'Sample District Hospital')
          .toList();
      expect(tied.map((f) => f.id), ['node/6001', 'way/6002']);
      expect(tied[0].distanceKm, tied[1].distanceKm);
      final stored = FakeFacilityRepository.fixtures
          .where((f) => f.name == 'Sample District Hospital')
          .map((f) => f.id)
          .toList();
      expect(stored, ['way/6002', 'node/6001']);
    });

    test('drops facilities outside the radius', () async {
      final near = await repo.findNearby(
        FacilityQuery(lat: _manilaLat, lon: _manilaLon, radiusKm: 5),
      );
      expect(near, isNotEmpty);
      expect(near.every((f) => f.distanceKm <= 5), isTrue);
      expect(near.any((f) => f.id == 'node/3001'), isFalse);
    });

    test('returns nothing far from Metro Manila', () async {
      final cebu = await repo.findNearby(
        FacilityQuery(lat: 10.3157, lon: 123.8854),
      );
      expect(cebu, isEmpty);
    });

    test('returns at most 100 results', () async {
      final many = FakeFacilityRepository(
        facilities: [
          for (var i = 0; i < 150; i++)
            Facility(
              id: 'node/$i',
              name: 'Clinic $i',
              type: FacilityType.clinic,
              specialties: const {},
              lat: _manilaLat + i * 0.0001,
              lon: _manilaLon,
              distanceKm: 0,
            ),
        ],
      );
      final result = await many.findNearby(_all());
      expect(result, hasLength(100));
      expect(result.first.id, 'node/0');
    });

    test('records calls and the last query', () async {
      final fresh = FakeFacilityRepository();
      expect(fresh.callCount, 0);
      expect(fresh.lastQuery, isNull);
      final q = _all();
      await fresh.findNearby(q);
      await fresh.findNearby(q);
      expect(fresh.callCount, 2);
      expect(fresh.lastQuery, same(q));
    });

    test('waits for the configured latency', () async {
      final slow = FakeFacilityRepository(
        latency: const Duration(milliseconds: 50),
      );
      final watch = Stopwatch()..start();
      await slow.findNearby(_all());
      expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(45));
    });
  });

  group('empty mode', () {
    test('returns an empty list', () async {
      expect(await FakeFacilityRepository.empty().findNearby(_all()), isEmpty);
    });
  });

  group('error mode', () {
    for (final kind in FacilityErrorKind.values) {
      test('throws ${kind.name}', () async {
        final repo = FakeFacilityRepository.failing(kind);
        await expectLater(
          repo.findNearby(_all()),
          throwsA(
            isA<FacilityException>()
                .having((e) => e.kind, 'kind', kind)
                .having((e) => e.message, 'message', isNotEmpty)
                .having(
                  (e) => e.message,
                  'message',
                  isNot(contains(_manilaLat.toString())),
                ),
          ),
        );
        expect(repo.callCount, 1);
      });
    }
  });
}

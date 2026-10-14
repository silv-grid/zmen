import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';

Map<String, dynamic> node(
  Map<String, String> tags, {
  String type = 'node',
  int id = 123,
  Object? lat = 14.6,
  Object? lon = 121.0,
}) => {
  'type': type,
  'id': id,
  'lat': ?lat,
  'lon': ?lon,
  'tags': {'name': 'Test Place', 'amenity': 'hospital', ...tags},
};

Facility? parse(Map<String, dynamic> element) =>
    Facility.fromOverpassElement(element, centerLat: 14.6, centerLon: 121.0);

void main() {
  group('model', () {
    test('enums match the contract', () {
      expect(FacilityType.values.map((e) => e.name), [
        'hospital',
        'clinic',
        'doctor',
      ]);
      expect(Specialty.values.map((e) => e.name), [
        'urology',
        'andrology',
        'fertility',
        'general',
      ]);
    });

    test('exposes every contract field', () {
      final f = parse(
        node({
          'phone': '+63 2 1234',
          'addr:street': 'Main St',
          'addr:housenumber': '5',
          'addr:city': 'Manila',
          'opening_hours': 'Mo-Fr 08:00-17:00',
          'healthcare:speciality': 'urology',
        }),
      )!;
      expect(f.id, 'node/123');
      expect(f.name, 'Test Place');
      expect(f.type, FacilityType.hospital);
      expect(f.specialties, {Specialty.urology});
      expect(f.lat, 14.6);
      expect(f.lon, 121.0);
      expect(f.distanceKm, 0);
      expect(f.phone, '+63 2 1234');
      expect(f.address, 'Main St 5, Manila');
      expect(f.openingHours, 'Mo-Fr 08:00-17:00');
    });
  });

  group('id', () {
    test('node and way ids', () {
      expect(parse(node({}))!.id, 'node/123');
      expect(
        parse(node({}, type: 'way', id: 456, lat: null, lon: null))?.id,
        isNull, // way without center is dropped
      );
      expect(
        parse({
          'type': 'way',
          'id': 456,
          'center': {'lat': 14.6, 'lon': 121.0},
          'tags': {'name': 'X', 'amenity': 'clinic'},
        })!.id,
        'way/456',
      );
    });
  });

  group('type', () {
    final cases = <Map<String, String>, FacilityType>{
      {'amenity': 'hospital'}: FacilityType.hospital,
      {'healthcare': 'hospital'}: FacilityType.hospital,
      {'amenity': 'clinic'}: FacilityType.clinic,
      {'healthcare': 'clinic'}: FacilityType.clinic,
      {'amenity': 'doctors'}: FacilityType.doctor,
      {'healthcare': 'doctor'}: FacilityType.doctor,
    };
    cases.forEach((tags, expected) {
      test('$tags -> $expected', () {
        final element = node({});
        (element['tags'] as Map).remove('amenity');
        (element['tags'] as Map).addAll(tags);
        expect(parse(element)!.type, expected);
      });
    });

    test('hospital wins over clinic when both are tagged', () {
      final f = parse(node({'amenity': 'hospital', 'healthcare': 'clinic'}));
      expect(f!.type, FacilityType.hospital);
    });

    test('element with no matching tag is dropped', () {
      expect(parse(node({'amenity': 'pharmacy'})), isNull);
    });
  });

  group('specialties', () {
    Set<Specialty> specs(String? v) =>
        parse(node({'healthcare:speciality': ?v}))!.specialties;

    test('split on ;', () {
      expect(specs('urology;andrology'), {
        Specialty.urology,
        Specialty.andrology,
      });
    });
    test('fertility, reproductive_medicine and infertility', () {
      expect(specs('fertility'), {Specialty.fertility});
      expect(specs('reproductive_medicine'), {Specialty.fertility});
      expect(specs('infertility'), {Specialty.fertility});
    });
    test('general', () => expect(specs('general'), {Specialty.general}));
    test('unknown values are dropped', () {
      expect(specs('cardiology;urology'), {Specialty.urology});
      expect(specs('cardiology'), isEmpty);
    });
    test('whitespace and case are normalized', () {
      expect(specs(' Urology ; ANDROLOGY'), {
        Specialty.urology,
        Specialty.andrology,
      });
    });
    test('absent gives empty', () => expect(specs(null), isEmpty));
  });

  group('phone', () {
    test('phone preferred over contact:phone', () {
      expect(parse(node({'phone': '1', 'contact:phone': '2'}))!.phone, '1');
    });
    test('contact:phone fallback', () {
      expect(parse(node({'contact:phone': '2'}))!.phone, '2');
    });
    test('blank phone falls through', () {
      expect(parse(node({'phone': ' ', 'contact:phone': '2'}))!.phone, '2');
    });
    test('null when absent', () => expect(parse(node({}))!.phone, isNull));
  });

  group('address', () {
    String? addr(Map<String, String> t) => parse(node(t))!.address;
    test('street, number and city', () {
      expect(
        addr({
          'addr:street': 'Main St',
          'addr:housenumber': '5',
          'addr:city': 'Manila',
        }),
        'Main St 5, Manila',
      );
    });
    test('street and city', () {
      expect(
        addr({'addr:street': 'Main St', 'addr:city': 'Manila'}),
        'Main St, Manila',
      );
    });
    test('street and number only', () {
      expect(
        addr({'addr:street': 'Main St', 'addr:housenumber': '5'}),
        'Main St 5',
      );
    });
    test('city only', () {
      expect(addr({'addr:city': 'Manila'}), 'Manila');
    });
    test('no parts gives null', () => expect(addr({}), isNull));
  });

  group('opening hours', () {
    test('raw value', () {
      expect(parse(node({'opening_hours': '24/7'}))!.openingHours, '24/7');
    });
    test('null when absent', () {
      expect(parse(node({}))!.openingHours, isNull);
    });
  });

  group('coordinates', () {
    test('node lat/lon', () {
      final f = parse(node({}, lat: 14.5, lon: 120.9))!;
      expect((f.lat, f.lon), (14.5, 120.9));
    });
    for (final t in ['way', 'relation']) {
      test('$t uses center', () {
        final f = parse({
          'type': t,
          'id': 1,
          'center': {'lat': 10.3, 'lon': 123.9},
          'tags': {'name': 'X', 'amenity': 'hospital'},
        })!;
        expect((f.lat, f.lon), (10.3, 123.9));
      });
    }
    test('missing coordinates are dropped', () {
      expect(parse(node({}, lat: null, lon: null)), isNull);
    });
    test('only one coordinate is dropped', () {
      expect(parse(node({}, lon: null)), isNull);
      expect(parse(node({}, lat: null)), isNull);
    });
    test('lat 0 is kept', () {
      expect(parse(node({}, lat: 0, lon: 0)), isNotNull);
    });
  });

  group('name', () {
    test('missing, empty and blank are dropped', () {
      final missing = node({});
      (missing['tags'] as Map).remove('name');
      expect(parse(missing), isNull);
      expect(parse(node({'name': ''})), isNull);
      expect(parse(node({'name': '   '})), isNull);
    });
    test('trimmed', () {
      expect(parse(node({'name': '  Foo  '}))!.name, 'Foo');
    });
  });

  group('distance', () {
    test('haversine for a known pair', () {
      // Manila (14.5995, 120.9842) to Quezon City (14.6760, 121.0437): ~10.5 km
      final km = haversineKm(14.5995, 120.9842, 14.6760, 121.0437);
      expect(km, closeTo(10.5, 0.5));
    });
    test('zero at the center', () {
      expect(haversineKm(14.6, 121.0, 14.6, 121.0), 0);
    });
    test('distanceKm is computed from the query center', () {
      final f = Facility.fromOverpassElement(
        node({}, lat: 14.6760, lon: 121.0437),
        centerLat: 14.5995,
        centerLon: 120.9842,
      )!;
      expect(f.distanceKm, closeTo(10.5, 0.5));
    });
  });

  // ELE-47: edge cases.
  group('type precedence (ELE-47)', () {
    FacilityType? typeOf(Map<String, String> tags) {
      final element = node({});
      (element['tags'] as Map).remove('amenity');
      (element['tags'] as Map).addAll(tags);
      return parse(element)?.type;
    }

    test('clinic wins over doctor', () {
      expect(
        typeOf({'amenity': 'clinic', 'healthcare': 'doctor'}),
        FacilityType.clinic,
      );
      expect(
        typeOf({'amenity': 'doctors', 'healthcare': 'clinic'}),
        FacilityType.clinic,
      );
    });
    test('hospital wins over doctor', () {
      expect(
        typeOf({'amenity': 'hospital', 'healthcare': 'doctor'}),
        FacilityType.hospital,
      );
      expect(
        typeOf({'amenity': 'doctors', 'healthcare': 'hospital'}),
        FacilityType.hospital,
      );
    });
    test('hospital wins over clinic across amenity and healthcare', () {
      expect(
        typeOf({'amenity': 'clinic', 'healthcare': 'hospital'}),
        FacilityType.hospital,
      );
    });
    test('a known tag wins over an unrelated value in the other key', () {
      expect(
        typeOf({'amenity': 'pharmacy', 'healthcare': 'doctor'}),
        FacilityType.doctor,
      );
      expect(
        typeOf({'amenity': 'doctors', 'healthcare': 'pharmacy'}),
        FacilityType.doctor,
      );
    });
  });

  group('specialties edge cases (ELE-47)', () {
    Set<Specialty> specs(Object? v) {
      final element = node({});
      element['tags'] = {
        ...(element['tags'] as Map),
        'healthcare:speciality': v,
      };
      return parse(element)!.specialties;
    }

    test('synonyms of the same specialty collapse', () {
      expect(specs('fertility;infertility;reproductive_medicine'), {
        Specialty.fertility,
      });
    });
    test('empty segments are ignored', () {
      expect(specs(';;urology;'), {Specialty.urology});
      expect(specs(';'), isEmpty);
      expect(specs(''), isEmpty);
    });
    test('all four specialties together', () {
      expect(specs('urology;andrology;fertility;general'), {
        Specialty.urology,
        Specialty.andrology,
        Specialty.fertility,
        Specialty.general,
      });
    });
    test('known values among many unknown ones', () {
      expect(specs('cardiology;paediatrics;andrology;dermatology'), {
        Specialty.andrology,
      });
    });
    test('a non-string value gives empty', () {
      expect(specs(['urology']), isEmpty);
      expect(specs(5), isEmpty);
    });
  });

  group('coordinate and tag shape edge cases (ELE-47)', () {
    Map<String, dynamic> way(Object? center) => {
      'type': 'way',
      'id': 7,
      'center': ?center,
      'tags': {'name': 'X', 'amenity': 'hospital'},
    };

    test('way with a center holding only one coordinate is dropped', () {
      expect(parse(way({'lat': 14.6})), isNull);
      expect(parse(way({'lon': 121.0})), isNull);
    });
    test('way whose center is not a map is dropped', () {
      expect(parse(way('14.6,121.0')), isNull);
      expect(parse(way([14.6, 121.0])), isNull);
    });
    test('way with no center is dropped', () {
      expect(parse(way(null)), isNull);
    });
    test('string coordinates are dropped', () {
      expect(parse(node({}, lat: '14.6', lon: '121.0')), isNull);
    });
    test('integer coordinates are kept as doubles', () {
      final f = parse(node({}, lat: 15, lon: 121))!;
      expect((f.lat, f.lon), (15.0, 121.0));
    });
    test('center lat 0 and lon 0 are kept for a way', () {
      final f = parse(way({'lat': 0, 'lon': 0}))!;
      expect((f.lat, f.lon), (0.0, 0.0));
    });
    test('a non-string name is dropped', () {
      final element = node({});
      element['tags'] = {...(element['tags'] as Map), 'name': 42};
      expect(parse(element), isNull);
    });
    test('missing or non-map tags are dropped', () {
      expect(parse({'type': 'node', 'id': 1, 'lat': 1, 'lon': 1}), isNull);
      expect(
        parse({'type': 'node', 'id': 1, 'lat': 1, 'lon': 1, 'tags': 'x'}),
        isNull,
      );
    });
  });

  group('distance edge cases (ELE-47)', () {
    const halfCircumferenceKm = 20015.087;

    test('across the antimeridian is short, not the long way round', () {
      // 1 degree of longitude on the equator is about 111.19 km.
      expect(haversineKm(0, 179.5, 0, -179.5), closeTo(111.19, 0.1));
      expect(haversineKm(0, -179.5, 0, 179.5), closeTo(111.19, 0.1));
    });
    test('antimeridian at a Philippine-ish latitude', () {
      // 0.2 degrees of longitude at lat 14.6 is about 21.5 km.
      expect(haversineKm(14.6, 179.9, 14.6, -179.9), closeTo(21.5, 0.2));
    });
    test('antipodal points are half the circumference apart', () {
      expect(haversineKm(0, 0, 0, 180), closeTo(halfCircumferenceKm, 0.5));
      expect(haversineKm(10, 20, -10, -160), closeTo(halfCircumferenceKm, 0.5));
    });
    test('pole to pole', () {
      expect(haversineKm(90, 0, -90, 0), closeTo(halfCircumferenceKm, 0.5));
    });
    test('antipodal and pole results are finite', () {
      for (final km in [
        haversineKm(0, 0, 0, 180),
        haversineKm(90, 0, -90, 0),
        haversineKm(45, 10, -45, -170),
      ]) {
        expect(km.isNaN, isFalse);
        expect(km.isFinite, isTrue);
      }
    });
    test('the longitude is irrelevant at a pole', () {
      expect(haversineKm(90, 0, 90, 180), closeTo(0, 1e-6));
    });
    test('symmetric and never negative', () {
      final pairs = [
        (14.6, 121.0, 10.3, 123.9),
        (0.0, 179.0, 0.0, -179.0),
        (-33.9, 151.2, 51.5, -0.1),
      ];
      for (final p in pairs) {
        final ab = haversineKm(p.$1, p.$2, p.$3, p.$4);
        final ba = haversineKm(p.$3, p.$4, p.$1, p.$2);
        expect(ab, closeTo(ba, 1e-9));
        expect(ab, greaterThanOrEqualTo(0));
      }
    });
    test('a facility across the antimeridian gets the short distance', () {
      final f = Facility.fromOverpassElement(
        node({}, lat: 14.6, lon: -179.9),
        centerLat: 14.6,
        centerLon: 179.9,
      )!;
      expect(f.distanceKm, closeTo(21.5, 0.2));
    });
  });

  group('coordinate range (ELE-77)', () {
    Map<String, dynamic> way({Object? lat = 14.6, Object? lon = 121.0}) => {
      'type': 'way',
      'id': 7,
      'center': {'lat': ?lat, 'lon': ?lon},
      'tags': {'name': 'X', 'amenity': 'hospital'},
    };

    final kept = <String, List<num>>{
      'lat 90': [90, 0],
      'lat -90': [-90, 0],
      'lon 180': [0, 180],
      'lon -180': [0, -180],
    };
    final dropped = <String, List<num>>{
      'lat 90.0001': [90.0001, 0],
      'lat -90.0001': [-90.0001, 0],
      'lon 180.0001': [0, 180.0001],
      'lon -180.0001': [0, -180.0001],
      'lat 91': [91, 121],
      'lon 500': [14.6, 500],
    };

    kept.forEach((label, v) {
      test('node $label is kept', () {
        final f = parse(node({}, lat: v[0], lon: v[1]))!;
        expect((f.lat, f.lon), (v[0].toDouble(), v[1].toDouble()));
        expect(f.distanceKm.isFinite, isTrue);
      });
      test('way center $label is kept', () {
        expect(parse(way(lat: v[0], lon: v[1])), isNotNull);
      });
    });

    dropped.forEach((label, v) {
      test('node $label is dropped', () {
        expect(parse(node({}, lat: v[0], lon: v[1])), isNull);
      });
      test('way center $label is dropped', () {
        expect(parse(way(lat: v[0], lon: v[1])), isNull);
      });
    });

    test('relation center out of range is dropped', () {
      final e = way(lat: 91)..['type'] = 'relation';
      expect(parse(e), isNull);
    });

    final nonNumeric = <String, Object?>{
      'string "12.3"': '12.3',
      'string "14.6"': '14.6',
      'bool': true,
      'NaN': double.nan,
      'Infinity': double.infinity,
      '-Infinity': double.negativeInfinity,
    };
    nonNumeric.forEach((label, bad) {
      test('node lat $label is dropped', () {
        expect(parse(node({}, lat: bad)), isNull);
      });
      test('node lon $label is dropped', () {
        expect(parse(node({}, lon: bad)), isNull);
      });
      test('way center lat $label is dropped', () {
        expect(parse(way(lat: bad)), isNull);
      });
      test('way center lon $label is dropped', () {
        expect(parse(way(lon: bad)), isNull);
      });
    });

    test('null center coordinates are dropped', () {
      expect(parse(way(lat: null)), isNull);
      expect(parse(way(lon: null)), isNull);
    });

    test('out-of-range own lat is not rescued by a valid center', () {
      final e = node({}, lat: 91, lon: 121.0)
        ..['center'] = {'lat': 14.6, 'lon': 121.0};
      expect(parse(e), isNull);
    });
    test('out-of-range own lon is not rescued by a valid center', () {
      final e = node({}, lat: 14.6, lon: 500)
        ..['center'] = {'lat': 14.6, 'lon': 121.0};
      expect(parse(e), isNull);
    });
  });
}

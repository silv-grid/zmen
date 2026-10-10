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
}

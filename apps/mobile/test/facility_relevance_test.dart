// The contract names the function `matches`, which clashes with the matcher.
import 'package:flutter_test/flutter_test.dart' hide matches;
import 'package:zmen_mobile/data/models/risk_level.dart';
import 'package:zmen_mobile/features/doctor/domain/facility.dart';
import 'package:zmen_mobile/features/doctor/domain/facility_relevance.dart';

Facility facility({
  FacilityType type = FacilityType.clinic,
  Set<Specialty> specialties = const {},
}) => Facility(
  id: 'node/1',
  name: 'Test Place',
  type: type,
  specialties: specialties,
  lat: 14.6,
  lon: 121.0,
  distanceKm: 1,
);

void main() {
  group('defaultFilterFor', () {
    ScreeningContext ctx(
      RiskLevel risk, {
      bool ph = false,
      bool conc = false,
    }) => ScreeningContext(
      risk: risk,
      phAbnormal: ph,
      concentrationAbnormal: conc,
    );

    final cases = <String, (ScreeningContext?, FacilityFilter)>{
      // Section 5 table 1, one case per row.
      'no context': (null, FacilityFilter.allNearby),
      'high risk': (ctx(RiskLevel.high), FacilityFilter.urology),
      'low, concentration abnormal': (
        ctx(RiskLevel.low, conc: true),
        FacilityFilter.fertility,
      ),
      'low, pH abnormal only': (
        ctx(RiskLevel.low, ph: true),
        FacilityFilter.urology,
      ),
      'low, all normal': (ctx(RiskLevel.low), FacilityFilter.allNearby),
      'unknown risk': (ctx(RiskLevel.unknown), FacilityFilter.allNearby),
      // Edge cases beyond the tables: they pin our reading of the contract.
      'low, both abnormal: concentration wins': (
        ctx(RiskLevel.low, ph: true, conc: true),
        FacilityFilter.fertility,
      ),
      'high, all normal flags: still urology': (
        ctx(RiskLevel.high),
        FacilityFilter.urology,
      ),
      'unknown, both abnormal: still all nearby': (
        ctx(RiskLevel.unknown, ph: true, conc: true),
        FacilityFilter.allNearby,
      ),
    };

    cases.forEach((name, c) {
      test(name, () => expect(defaultFilterFor(c.$1), c.$2));
    });
  });

  group('matches', () {
    final cases =
        <String, (Facility, FacilityFilter, bool)>{
          // Section 5 table 2.
          'all nearby matches a bare clinic': (
            facility(),
            FacilityFilter.allNearby,
            true,
          ),
          'all nearby matches a doctor with specialties': (
            facility(
              type: FacilityType.doctor,
              specialties: {Specialty.fertility},
            ),
            FacilityFilter.allNearby,
            true,
          ),
          'urology matches urology': (
            facility(specialties: {Specialty.urology}),
            FacilityFilter.urology,
            true,
          ),
          'urology matches andrology': (
            facility(specialties: {Specialty.andrology}),
            FacilityFilter.urology,
            true,
          ),
          'urology rejects fertility only': (
            facility(specialties: {Specialty.fertility}),
            FacilityFilter.urology,
            false,
          ),
          'urology rejects no specialties': (
            facility(),
            FacilityFilter.urology,
            false,
          ),
          'general hospital matches a hospital': (
            facility(type: FacilityType.hospital),
            FacilityFilter.generalHospital,
            true,
          ),
          'general hospital rejects a clinic with general specialty': (
            facility(specialties: {Specialty.general}),
            FacilityFilter.generalHospital,
            false,
          ),
          'general hospital rejects a doctor': (
            facility(type: FacilityType.doctor),
            FacilityFilter.generalHospital,
            false,
          ),
          'fertility matches fertility': (
            facility(specialties: {Specialty.fertility}),
            FacilityFilter.fertility,
            true,
          ),
          'fertility matches andrology': (
            facility(specialties: {Specialty.andrology}),
            FacilityFilter.fertility,
            true,
          ),
          'fertility rejects urology only': (
            facility(specialties: {Specialty.urology}),
            FacilityFilter.fertility,
            false,
          ),
          'fertility rejects no specialties': (
            facility(),
            FacilityFilter.fertility,
            false,
          ),
        };

    cases.forEach((name, c) {
      test(name, () => expect(matches(c.$1, c.$2), c.$3));
    });
  });

  // ELE-47: exhaustive tables, with expectations written from the contract.
  group('enum names (ELE-47)', () {
    test('FacilityFilter matches the contract', () {
      expect(FacilityFilter.values.map((e) => e.name), [
        'allNearby',
        'urology',
        'generalHospital',
        'fertility',
      ]);
    });
  });

  group('defaultFilterFor, full matrix (ELE-47)', () {
    // Contract §5: high -> urology; low -> fertility if concentration is
    // abnormal, else urology if pH is abnormal, else all nearby;
    // unknown -> all nearby.
    FacilityFilter expected(RiskLevel risk, bool ph, bool conc) {
      switch (risk) {
        case RiskLevel.high:
          return FacilityFilter.urology;
        case RiskLevel.unknown:
          return FacilityFilter.allNearby;
        case RiskLevel.low:
          if (conc) return FacilityFilter.fertility;
          if (ph) return FacilityFilter.urology;
          return FacilityFilter.allNearby;
      }
    }

    for (final risk in RiskLevel.values) {
      for (final ph in [false, true]) {
        for (final conc in [false, true]) {
          test('${risk.name}, ph=$ph, concentration=$conc', () {
            final context = ScreeningContext(
              risk: risk,
              phAbnormal: ph,
              concentrationAbnormal: conc,
            );
            expect(defaultFilterFor(context), expected(risk, ph, conc));
          });
        }
      }
    }

    test('the matrix covers every RiskLevel', () {
      expect(RiskLevel.values, hasLength(3));
    });
  });

  group('matches, full cross product (ELE-47)', () {
    // Contract §5 chip table, written independently of the implementation.
    bool expected(
      FacilityType type,
      Set<Specialty> specs,
      FacilityFilter filter,
    ) => switch (filter) {
      FacilityFilter.allNearby => true,
      FacilityFilter.urology =>
        specs.contains(Specialty.urology) ||
            specs.contains(Specialty.andrology),
      FacilityFilter.generalHospital => type == FacilityType.hospital,
      FacilityFilter.fertility =>
        specs.contains(Specialty.fertility) ||
            specs.contains(Specialty.andrology),
    };

    final specSets = <Set<Specialty>>[
      const {},
      for (final s in Specialty.values) {s},
      const {Specialty.urology, Specialty.fertility},
      const {Specialty.general, Specialty.andrology},
      Set.of(Specialty.values),
    ];

    for (final type in FacilityType.values) {
      for (final specs in specSets) {
        for (final filter in FacilityFilter.values) {
          final label = specs.map((s) => s.name).join('+');
          test('${type.name} [${label.isEmpty ? 'none' : label}] '
              'x ${filter.name}', () {
            expect(
              matches(facility(type: type, specialties: specs), filter),
              expected(type, specs, filter),
            );
          });
        }
      }
    }

    test('general specialty alone never matches a chip but All Nearby', () {
      final f = facility(specialties: {Specialty.general});
      expect(matches(f, FacilityFilter.urology), isFalse);
      expect(matches(f, FacilityFilter.fertility), isFalse);
      expect(matches(f, FacilityFilter.generalHospital), isFalse);
      expect(matches(f, FacilityFilter.allNearby), isTrue);
    });
  });
}

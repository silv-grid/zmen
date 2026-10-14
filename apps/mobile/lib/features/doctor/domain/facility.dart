import 'dart:math' as math;

enum FacilityType { hospital, clinic, doctor }

/// Normalized specialties we care about. OSM values not in this list are dropped.
enum Specialty { urology, andrology, fertility, general }

/// One healthcare facility parsed from an OpenStreetMap Overpass element.
/// Contract: docs/contracts/hospitals.md §2.
class Facility {
  const Facility({
    required this.id,
    required this.name,
    required this.type,
    required this.specialties,
    required this.lat,
    required this.lon,
    required this.distanceKm,
    this.phone,
    this.address,
    this.openingHours,
  });

  /// Parses an Overpass element (`out center`). Returns null when the element
  /// is dropped: no name, no valid coordinates (missing, non-numeric or out of
  /// range), or not a hospital/clinic/doctor.
  /// [centerLat] and [centerLon] are the query center for [distanceKm].
  static Facility? fromOverpassElement(
    Map<String, dynamic> element, {
    required double centerLat,
    required double centerLon,
  }) {
    final tags = _tags(element);

    final name = _text(tags['name']);
    if (name == null) return null;

    final type = _typeOf(tags);
    if (type == null) return null;

    final center = element['center'];
    final lat = (element['lat'] ?? (center is Map ? center['lat'] : null));
    final lon = (element['lon'] ?? (center is Map ? center['lon'] : null));
    if (lat is! num || lon is! num) return null;
    // Bounds are inclusive. Comparisons with NaN are false, so NaN is dropped.
    final validRange = lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180;
    if (!validRange) return null;

    final street = _text(tags['addr:street']);
    final number = _text(tags['addr:housenumber']);
    final city = _text(tags['addr:city']);
    final line = [street, number].whereType<String>().join(' ');
    final address = [
      line,
      city,
    ].whereType<String>().where((s) => s.isNotEmpty).join(', ');

    return Facility(
      id: '${element['type']}/${element['id']}',
      name: name,
      type: type,
      specialties: _specialtiesOf(tags['healthcare:speciality']),
      lat: lat.toDouble(),
      lon: lon.toDouble(),
      distanceKm: haversineKm(
        centerLat,
        centerLon,
        lat.toDouble(),
        lon.toDouble(),
      ),
      phone: _text(tags['phone']) ?? _text(tags['contact:phone']),
      address: address.isEmpty ? null : address,
      openingHours: _text(tags['opening_hours']),
    );
  }

  final String id;
  final String name;
  final FacilityType type;
  final Set<Specialty> specialties;
  final double lat;
  final double lon;
  final double distanceKm;
  final String? phone;
  final String? address;
  final String? openingHours;

  static Map<String, dynamic> _tags(Map<String, dynamic> element) {
    final tags = element['tags'];
    return tags is Map ? tags.cast<String, dynamic>() : const {};
  }

  static String? _text(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static FacilityType? _typeOf(Map<String, dynamic> tags) {
    final amenity = tags['amenity'];
    final healthcare = tags['healthcare'];
    if (amenity == 'hospital' || healthcare == 'hospital') {
      return FacilityType.hospital;
    }
    if (amenity == 'clinic' || healthcare == 'clinic') {
      return FacilityType.clinic;
    }
    if (amenity == 'doctors' || healthcare == 'doctor') {
      return FacilityType.doctor;
    }
    return null;
  }

  static Set<Specialty> _specialtiesOf(Object? raw) {
    if (raw is! String) return const {};
    const mapping = {
      'urology': Specialty.urology,
      'andrology': Specialty.andrology,
      'fertility': Specialty.fertility,
      'reproductive_medicine': Specialty.fertility,
      'infertility': Specialty.fertility,
      'general': Specialty.general,
    };
    return {
      for (final part in raw.split(';')) ?mapping[part.trim().toLowerCase()],
    };
  }
}

/// Great-circle distance in kilometres.
double haversineKm(double lat1, double lon1, double lat2, double lon2) {
  const earthRadiusKm = 6371.0088;
  double rad(double deg) => deg * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final a =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * earthRadiusKm * math.asin(math.min(1.0, math.sqrt(a)));
}

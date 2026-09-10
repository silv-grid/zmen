import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../features/doctors/domain/nearby_facility.dart';

/// Queries OpenStreetMap's free, keyless Overpass API for nearby hospitals,
/// clinics, and urology-tagged facilities. Chosen over Google Places
/// specifically because it needs no billing account (docs/ARCHITECTURE.md
/// §3) — coverage varies by region since it depends on OSM's crowd-sourced
/// tagging, which is the trade-off for zero cost.
class OverpassClient {
  OverpassClient({http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  static const _endpoint = 'https://overpass-api.de/api/interpreter';

  final http.Client _http;

  Future<List<NearbyFacility>> findNearby({
    required double lat,
    required double lon,
    double radiusMeters = 15000,
  }) async {
    // Matches hospitals, and any clinic/doctor tagged with a urology
    // speciality. `out center` collapses ways/relations to a single point.
    final query =
        '''
[out:json][timeout:25];
(
  node["amenity"="hospital"](around:$radiusMeters,$lat,$lon);
  way["amenity"="hospital"](around:$radiusMeters,$lat,$lon);
  node["healthcare:speciality"="urology"](around:$radiusMeters,$lat,$lon);
  node["amenity"="doctors"]["healthcare:speciality"~"urology"](around:$radiusMeters,$lat,$lon);
);
out center 40;
''';

    final response = await _http
        .post(Uri.parse(_endpoint), body: {'data': query})
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception(
        'Overpass API returned ${response.statusCode}. It may be rate '
        'limiting — try again shortly.',
      );
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final elements = (body['elements'] as List?) ?? const [];

    final facilities = [
      for (final element in elements.cast<Map<String, dynamic>>())
        NearbyFacility.fromOverpassElement(element),
    ].where((f) => f.lat != 0 && f.lon != 0).toList();

    facilities.sort(
      (a, b) => _distanceSquared(
        lat,
        lon,
        a.lat,
        a.lon,
      ).compareTo(_distanceSquared(lat, lon, b.lat, b.lon)),
    );

    return facilities;
  }

  double _distanceSquared(double lat1, double lon1, double lat2, double lon2) {
    final dLat = lat1 - lat2;
    final dLon = lon1 - lon2;
    return dLat * dLat + dLon * dLon;
  }
}

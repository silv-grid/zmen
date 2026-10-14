import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../features/doctor/domain/facility.dart';
import '../../features/doctor/domain/facility_repository.dart';

/// Finds nearby facilities with a live OpenStreetMap Overpass query.
/// Contract: docs/contracts/hospitals.md §3 and §7.
///
/// Only the request carries the location, rounded to 3 decimals. Coordinates,
/// response bodies and remarks are never logged or put in exception messages.
class OverpassFacilityRepository implements FacilityRepository {
  OverpassFacilityRepository({
    http.Client? httpClient,
    Duration timeout = const Duration(seconds: 30),
  }) : _http = httpClient ?? http.Client(),
       _requestTimeout = timeout;

  static const _endpoint = 'https://overpass-api.de/api/interpreter';

  /// Overpass answers 406 to the default Dart User-Agent, so every request
  /// identifies the app. Matches the map tile layer's user-agent package name.
  static const userAgent = 'health.zmen.zmen_mobile';

  /// Server-side cap. It is larger than [maxResults] because Overpass does not
  /// return elements in distance order, so a cap of 100 could drop the nearest.
  static const _serverLimit = 500;
  static const maxResults = 100;

  final http.Client _http;
  final Duration _requestTimeout;

  @override
  Future<List<Facility>> findNearby(FacilityQuery query) async {
    final http.Response response;
    try {
      response = await _http
          .post(
            Uri.parse(_endpoint),
            headers: {'User-Agent': userAgent},
            body: {'data': _buildQuery(query)},
          )
          .timeout(_requestTimeout);
    } on TimeoutException {
      throw const FacilityException(
        FacilityErrorKind.timeout,
        'The facility search timed out.',
      );
    } on Exception {
      // SocketException, HandshakeException, http.ClientException and any
      // other transport failure.
      throw const FacilityException(
        FacilityErrorKind.network,
        'Could not reach the facility service.',
      );
    }

    _checkStatus(response.statusCode);

    final body = _decode(response.body);
    _checkRemark(body['remark']);

    final elements = body['elements'];
    if (elements is! List) throw _bad('The response has no elements list.');

    final byId = <String, Facility>{};
    for (final element in elements) {
      if (element is! Map) continue;
      final facility = Facility.fromOverpassElement(
        element.cast<String, dynamic>(),
        centerLat: query.lat,
        centerLon: query.lon,
      );
      if (facility != null) byId.putIfAbsent(facility.id, () => facility);
    }

    final facilities = byId.values.toList()..sort(_byDistanceNameId);
    return facilities.take(maxResults).toList();
  }

  static String _buildQuery(FacilityQuery q) {
    final around =
        '(around:${(q.radiusKm * 1000).round()},'
        '${q.lat.toStringAsFixed(3)},${q.lon.toStringAsFixed(3)})';
    return '''
[out:json][timeout:25];
(
  nwr["amenity"~"^(hospital|clinic|doctors)\$"]$around;
  nwr["healthcare"~"^(hospital|clinic|doctor)\$"]$around;
);
out center $_serverLimit;
''';
  }

  static void _checkStatus(int status) {
    if (status == 200) return;
    if (status == 429 || status == 504) {
      throw const FacilityException(
        FacilityErrorKind.rateLimited,
        'The facility service is busy.',
      );
    }
    if (status >= 500 && status < 600) {
      throw const FacilityException(
        FacilityErrorKind.serverError,
        'The facility service had an error.',
      );
    }
    throw _bad('Unexpected status from the facility service.');
  }

  static Map<String, dynamic> _decode(String text) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw _bad('The response is not valid JSON.');
    }
    if (decoded is! Map) throw _bad('The response has an unexpected shape.');
    return decoded.cast<String, dynamic>();
  }

  /// Overpass can answer 200 with a runtime-error remark and partial results.
  /// That is never a success.
  static void _checkRemark(Object? remark) {
    if (remark is! String) return;
    final text = remark.toLowerCase();
    if (!text.contains('runtime error')) return;
    if (text.contains('timed out') || text.contains('timeout')) {
      throw const FacilityException(
        FacilityErrorKind.timeout,
        'The facility search timed out on the server.',
      );
    }
    throw const FacilityException(
      FacilityErrorKind.serverError,
      'The facility service had a runtime error.',
    );
  }

  static FacilityException _bad(String message) =>
      FacilityException(FacilityErrorKind.badResponse, message);

  static int _byDistanceNameId(Facility a, Facility b) {
    final byDistance = a.distanceKm.compareTo(b.distanceKm);
    if (byDistance != 0) return byDistance;
    final byName = a.name.compareTo(b.name);
    if (byName != 0) return byName;
    return a.id.compareTo(b.id);
  }
}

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
    Duration timeout = const Duration(seconds: 55),
    this._cacheTtl = const Duration(minutes: 5),
    this._retryDelays = const [Duration(seconds: 2), Duration(seconds: 5)],
    this._totalLimit = const Duration(seconds: 90),
    DateTime Function()? now,
  }) : _http = httpClient ?? http.Client(),
       _requestTimeout = timeout,
       _now = now ?? DateTime.now;

  // ELE-102: the public Overpass instance was measured answering after 28-42 s
  // (2026-10-25, even for a trivial query), so the per-attempt timeout is 55 s
  // with a 50 s server timeout, and a timeout is never retried.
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
  final Duration _cacheTtl;
  final List<Duration> _retryDelays;
  final Duration _totalLimit;
  final DateTime Function() _now;

  /// A retry-after hint is honored up to this long.
  static const _maxRetryAfter = Duration(seconds: 8);

  // Memory only, cleared on restart: nothing is persisted (contract §7).
  // Keyed on the `around:` clause exactly as sent, so two queries share work
  // only when they would be the same request. Distances in a shared result are
  // relative to the first caller's center; the difference is under ~80 m
  // (3-decimal rounding) and is shown rounded to 0.1 km.
  final _inFlight = <String, Future<List<Facility>>>{};
  final _cache = <String, ({DateTime at, List<Facility> facilities})>{};

  @override
  Future<List<Facility>> findNearby(FacilityQuery query) {
    final key = _around(query);
    final cached = _cache[key];
    if (cached != null && _now().difference(cached.at) < _cacheTtl) {
      return Future.value(List.of(cached.facilities));
    }
    _cache.remove(key);
    final shared = _inFlight[key] ??= _load(key, query);
    return shared.then((facilities) => List.of(facilities));
  }

  Future<List<Facility>> _load(String key, FacilityQuery query) async {
    try {
      final facilities = await _fetchWithRetry(query);
      _cache[key] = (at: _now(), facilities: facilities);
      return facilities;
    } finally {
      // Errors are never cached; the next call starts a new request.
      _inFlight.remove(key);
    }
  }

  /// Overpass answers 429/504 when it has no free slot for this client, and a
  /// moment later the same query usually works.
  Future<List<Facility>> _fetchWithRetry(FacilityQuery query) async {
    final started = _now();
    for (var attempt = 0; ; attempt++) {
      try {
        return await _fetch(query);
      } on _Busy catch (busy) {
        if (attempt >= _retryDelays.length) throw busy.error;
        var delay = _retryDelays[attempt];
        final hint = busy.retryAfter;
        if (hint != null) {
          final capped = hint < _maxRetryAfter ? hint : _maxRetryAfter;
          if (capped > delay) delay = capped;
        }
        final elapsed = _now().difference(started);
        // A retry starts only if even a full-length attempt ends inside the limit.
        if (elapsed + delay + _requestTimeout > _totalLimit) throw busy.error;
        await Future<void>.delayed(delay);
      }
    }
  }

  Future<List<Facility>> _fetch(FacilityQuery query) async {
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

    _checkStatus(response);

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

  static String _around(FacilityQuery q) =>
      '(around:${(q.radiusKm * 1000).round()},'
      '${q.lat.toStringAsFixed(3)},${q.lon.toStringAsFixed(3)})';

  static String _buildQuery(FacilityQuery q) {
    final around = _around(q);
    return '''
[out:json][timeout:50];
(
  nwr["amenity"~"^(hospital|clinic|doctors)\$"]$around;
  nwr["healthcare"~"^(hospital|clinic|doctor)\$"]$around;
);
out center $_serverLimit;
''';
  }

  static void _checkStatus(http.Response response) {
    final status = response.statusCode;
    if (status == 200) return;
    if (status == 429 || status == 504) {
      final seconds = int.tryParse(response.headers['retry-after'] ?? '');
      throw _Busy(
        const FacilityException(
          FacilityErrorKind.rateLimited,
          'The facility service is busy.',
        ),
        seconds == null || seconds < 0 ? null : Duration(seconds: seconds),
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

/// A 429/504 answer: retried inside the repository, surfaced as [error] when
/// the retries run out.
class _Busy implements Exception {
  const _Busy(this.error, this.retryAfter);
  final FacilityException error;
  final Duration? retryAfter;
}

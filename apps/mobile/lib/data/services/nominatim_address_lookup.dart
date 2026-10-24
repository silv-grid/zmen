import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../features/profile/domain/address_lookup.dart';

/// Reverse geocoding through OpenStreetMap's public Nominatim service.
/// Contract: docs/contracts/hospitals.md, "Address lookup (ELE-103)".
///
/// The only place the coordinates go is the request, rounded to 4 decimals
/// (about 11 m). Coordinates and response bodies are never logged, stored or
/// put in exception messages. No retries: one call per user action.
class NominatimAddressLookup implements AddressLookup {
  NominatimAddressLookup({
    http.Client? httpClient,
    this._timeout = const Duration(seconds: 8),
  }) : _http = httpClient ?? http.Client();

  static const _host = 'nominatim.openstreetmap.org';

  /// Same app identity as the Overpass and tile requests (OSM usage policy).
  static const userAgent = 'health.zmen.zmen_mobile';

  final http.Client _http;
  final Duration _timeout;

  @override
  Future<AddressLookupResult> addressFor(
    ({double lat, double lon}) position,
  ) async {
    final uri = Uri.https(_host, '/reverse', {
      'format': 'jsonv2',
      'lat': position.lat.toStringAsFixed(4),
      'lon': position.lon.toStringAsFixed(4),
      'zoom': '18',
      'addressdetails': '1',
      'accept-language': 'en',
    });
    final http.Response response;
    try {
      response = await _http
          .get(uri, headers: {'User-Agent': userAgent})
          .timeout(_timeout);
    } on TimeoutException {
      return const AddressUnavailable(AddressFailure.timeout);
    } on Exception {
      return const AddressUnavailable(AddressFailure.offline);
    }

    // 429, 5xx and anything else but 200 are the service's problem.
    if (response.statusCode != 200) {
      return const AddressUnavailable(AddressFailure.serviceError);
    }

    final Object? body;
    try {
      body = jsonDecode(response.body);
    } on FormatException {
      return const AddressUnavailable(AddressFailure.serviceError);
    }
    if (body is! Map) {
      return const AddressUnavailable(AddressFailure.serviceError);
    }
    final parts = body['address'];
    if (body['error'] != null || parts is! Map) {
      return const AddressUnavailable(AddressFailure.noResult);
    }
    final address = _format(parts.cast<String, dynamic>());
    return address == null
        ? const AddressUnavailable(AddressFailure.noResult)
        : AddressFound(address);
  }

  /// "house road, neighbourhood, city, province" from whichever parts exist.
  /// `display_name` is not used: it is long and lists every admin level.
  static String? _format(Map<String, dynamic> a) {
    String? pick(List<String> keys) {
      for (final key in keys) {
        final value = a[key];
        if (value is String && value.trim().isNotEmpty) return value.trim();
      }
      return null;
    }

    final house = pick(['house_number']);
    final road = pick(['road', 'pedestrian', 'footway']);
    final street = [house, road].whereType<String>().join(' ');
    final parts = <String?>[
      street.isEmpty ? null : street,
      pick(['suburb', 'neighbourhood', 'quarter', 'village']),
      pick(['city', 'town', 'municipality', 'city_district']),
      pick(['state', 'province', 'region']),
    ].whereType<String>().toList();
    return parts.isEmpty ? null : parts.join(', ');
  }
}

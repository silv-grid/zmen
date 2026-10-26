import 'dart:convert';

import 'package:cross_file/cross_file.dart';
import 'package:http/http.dart' as http;

/// Thin client for the ZMEN AI server's PRO endpoints.
///
/// The base URL and API key are compiled in via `--dart-define` (see
/// `docs/SETUP.md`) rather than hardcoded, since the free-tier host URL
/// changes and the key must not be committed.
///
/// Images are handled as [XFile] and read via `readAsBytes()` rather than
/// `dart:io File` + a filesystem path — `dart:io` has no file access on
/// Flutter Web, so a path-based upload works on Android/iOS and throws on
/// web. Reading bytes works identically on every platform.
class AiClientException implements Exception {
  AiClientException(this.message);
  final String message;

  @override
  String toString() => message;
}

class AiClient {
  AiClient({String? baseUrl, String? apiKey, http.Client? httpClient})
    : baseUrl = _normalise(
        baseUrl ?? const String.fromEnvironment('AI_SERVER_URL'),
      ),
      _apiKey = apiKey ?? const String.fromEnvironment('AI_SERVER_API_KEY'),
      _http = httpClient ?? http.Client();

  /// Trimmed, without trailing slashes, so "https://host/" does not build
  /// "https://host//health" (ELE-132). Paths below always start with "/".
  final String baseUrl;

  static String _normalise(String url) =>
      url.trim().replaceFirst(RegExp(r'/+$'), '');
  final String _apiKey;
  final http.Client _http;

  Map<String, String> get _headers =>
      _apiKey.isEmpty ? {} : {'X-API-Key': _apiKey};

  /// Wakes a sleeping free-tier container. Fire this the moment the user
  /// opens the first PRO screen; do not await it before showing UI.
  Future<bool> ping() async {
    try {
      final response = await _http
          .get(Uri.parse('$baseUrl/health'), headers: _headers)
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> detectPh(XFile image) =>
      _uploadImage('/zmen-pro/detect-ph/', image);

  Future<Map<String, dynamic>> spermCount(XFile image) =>
      _uploadImage('/zmen-pro/sperm-count/', image);

  Future<Map<String, dynamic>> predict({
    required double spermConcentration,
    required double viscosity,
    required double phLevel,
  }) async {
    final response = await _http.post(
      Uri.parse('$baseUrl/zmen-pro/predict/'),
      headers: {..._headers, 'Content-Type': 'application/json'},
      body: jsonEncode({
        'sperm_concentration': spermConcentration,
        'viscosity': viscosity,
        'ph_level': phLevel,
      }),
    );
    return _decode(response);
  }

  Future<Map<String, dynamic>> _uploadImage(String path, XFile image) async {
    final bytes = await image.readAsBytes();
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'))
      ..headers.addAll(_headers)
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: image.name.isEmpty ? 'upload.jpg' : image.name,
        ),
      );

    final streamed = await _http
        .send(request)
        .timeout(
          const Duration(seconds: 60),
          onTimeout: () => throw AiClientException(
            'The AI server took too long to respond. It may be waking up from '
            'sleep — try again in a moment.',
          ),
        );
    final response = await http.Response.fromStream(streamed);
    return _decode(response);
  }

  Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw AiClientException('Unexpected server response.');
    }

    if (response.statusCode >= 400) {
      throw AiClientException(body['detail']?.toString() ?? 'Request failed.');
    }
    return body;
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zmen_mobile/data/services/ai_client.dart';

// QA2 verification of ELE-132: AiClient trims the base URL and strips
// trailing slashes once, in the constructor. These tests cover what the
// Backend tests do not: path prefixes, inner slashes, query strings, edge
// inputs, the AI_SERVER_URL define, and that headers, errors and timeouts
// behave the same with a slash-terminated base URL.

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

XFile _image() => XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'a.jpg');

/// Records every request and answers each with [respond].
class _Recorder {
  _Recorder(this.respond);
  final http.Response Function() respond;
  final requests = <http.BaseRequest>[];

  MockClient get client => MockClient.streaming((req, bodyStream) async {
    requests.add(req);
    await bodyStream.drain<void>();
    final r = respond();
    return http.StreamedResponse(
      Stream.value(r.bodyBytes),
      r.statusCode,
      headers: r.headers,
    );
  });
}

/// Calls all four endpoints and returns the URIs they requested.
Future<List<String>> _uris(AiClient ai, _Recorder rec) async {
  await ai.ping();
  await ai.predict(spermConcentration: 1, viscosity: 1, phLevel: 7);
  await ai.detectPh(_image());
  await ai.spermCount(_image());
  return [for (final r in rec.requests) r.url.toString()];
}

void main() {
  group('baseUrl value', () {
    const cases = {
      'https://h': 'https://h',
      'https://h/': 'https://h',
      'https://h///': 'https://h',
      '\t https://h/ \n': 'https://h',
      'https://h/api': 'https://h/api',
      'https://h/api/': 'https://h/api',
      'https://h/api//': 'https://h/api',
      'https://h//api/': 'https://h//api',
      'http://10.0.2.2:8000/': 'http://10.0.2.2:8000',
      '': '',
      '   ': '',
      '/': '',
    };
    cases.forEach((input, expected) {
      test('${jsonEncode(input)} becomes ${jsonEncode(expected)}', () {
        expect(AiClient(baseUrl: input, apiKey: '').baseUrl, expected);
      });
    });

    test('a query or fragment is left untouched, not rewritten', () {
      // Not a supported form (paths are appended after it), but the
      // normalisation must not alter anything before the trailing slashes.
      expect(
        AiClient(baseUrl: 'https://h/?x=1', apiKey: '').baseUrl,
        'https://h/?x=1',
      );
      expect(
        AiClient(baseUrl: 'https://h/#f/', apiKey: '').baseUrl,
        'https://h/#f',
      );
    });

    test('without an argument it uses the normalised AI_SERVER_URL define', () {
      const define = String.fromEnvironment('AI_SERVER_URL');
      final expected = define.trim().replaceFirst(RegExp(r'/+$'), '');
      expect(AiClient(apiKey: '').baseUrl, expected);
    });
  });

  group('requests with a path-prefixed base URL', () {
    for (final base in [
      'https://h/api',
      'https://h/api/',
      ' https://h/api// ',
    ]) {
      test('${jsonEncode(base)} keeps /api and has no double slash', () async {
        final rec = _Recorder(() => _json({'ok': true}));
        final ai = AiClient(baseUrl: base, apiKey: '', httpClient: rec.client);

        expect(await _uris(ai, rec), [
          'https://h/api/health',
          'https://h/api/zmen-pro/predict/',
          'https://h/api/zmen-pro/detect-ph/',
          'https://h/api/zmen-pro/sperm-count/',
        ]);
      });
    }
  });

  group('behaviour unchanged with a slash-terminated base URL', () {
    const base = 'https://h/';

    test('the API key header is still sent on every endpoint', () async {
      final rec = _Recorder(() => _json({'ok': true}));
      final ai = AiClient(baseUrl: base, apiKey: 'k9', httpClient: rec.client);

      await _uris(ai, rec);

      expect(rec.requests, hasLength(4));
      for (final r in rec.requests) {
        expect(r.headers['X-API-Key'], 'k9', reason: r.url.toString());
      }
    });

    test('a 4xx detail is still raised as AiClientException', () async {
      final rec = _Recorder(() => _json({'detail': 'bad input'}, 422));
      final ai = AiClient(baseUrl: base, apiKey: '', httpClient: rec.client);

      await expectLater(
        ai.predict(spermConcentration: 1, viscosity: 1, phLevel: 7),
        throwsA(
          isA<AiClientException>().having(
            (e) => e.message,
            'message',
            'bad input',
          ),
        ),
      );
      await expectLater(
        ai.detectPh(_image()),
        throwsA(isA<AiClientException>()),
      );
    });

    test('ping is still false on a non-200 status', () async {
      final rec = _Recorder(() => _json({}, 503));
      final ai = AiClient(baseUrl: base, apiKey: '', httpClient: rec.client);

      expect(await ai.ping(), isFalse);
      expect(rec.requests.single.url.toString(), 'https://h/health');
    });

    testWidgets('ping still times out to false after 5 seconds', (
      tester,
    ) async {
      final ai = AiClient(
        baseUrl: base,
        apiKey: '',
        httpClient: MockClient((_) => Completer<http.Response>().future),
      );
      bool? result;
      ai.ping().then((v) => result = v);

      await tester.pump(const Duration(seconds: 4));
      expect(result, isNull);
      await tester.pump(const Duration(seconds: 2));
      expect(result, isFalse);
    });

    testWidgets('a hung upload still throws "took too long" after 60s', (
      tester,
    ) async {
      final ai = AiClient(
        baseUrl: base,
        apiKey: '',
        httpClient: MockClient.streaming(
          (_, _) => Completer<http.StreamedResponse>().future,
        ),
      );
      Object? error;
      ai
          .spermCount(_image())
          .then(
            (_) {},
            onError: (e) {
              error = e;
            },
          );

      await tester.pump(const Duration(seconds: 59));
      expect(error, isNull);
      await tester.pump(const Duration(seconds: 2));
      expect(error, isA<AiClientException>());
      expect((error as AiClientException).message, contains('took too long'));
    });
  });
}

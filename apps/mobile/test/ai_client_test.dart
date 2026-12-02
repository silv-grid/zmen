import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zmen_mobile/data/services/ai_client.dart';

// Characterization tests: they pin AiClient as it behaves at baseline-handoff.
// A failing test here means behavior changed; update it only on purpose.

const _base = 'https://ai.test';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

/// Records the single request the client makes and answers with [respond].
class _Recorder {
  _Recorder(this.respond);
  final http.Response Function() respond;
  late http.BaseRequest request;
  late String body;

  /// Uploads use `MultipartRequest.send()`, which ignores the injected client
  /// and calls `http.Client()`, so they must run inside `runWithClient`.
  Future<T> scoped<T>(Future<T> Function() body) =>
      http.runWithClient(body, () => client);

  MockClient get client => MockClient.streaming((req, bodyStream) async {
    request = req;
    body = latin1.decode(await bodyStream.expand((c) => c).toList());
    final r = respond();
    return http.StreamedResponse(
      Stream.value(r.bodyBytes),
      r.statusCode,
      headers: r.headers,
    );
  });
}

const _bytes = [1, 2, 3, 4];

/// In memory. `XFile.fromData` carries no filename here, so `.name` is ''.
XFile _image({String name = ''}) =>
    XFile.fromData(Uint8List.fromList(_bytes), name: name);

/// A real file, so `.name` is the basename of its path.
XFile _imageFile(String name) {
  final dir = Directory.systemTemp.createTempSync('ai_client_test');
  addTearDown(() => dir.deleteSync(recursive: true));
  final file = File('${dir.path}/$name')..writeAsBytesSync(_bytes);
  return XFile(file.path);
}

Future<Object?> _errorOf(Future<Object?> Function() call) async {
  try {
    await call();
  } catch (e) {
    return e;
  }
  return null;
}

void main() {
  group('ping', () {
    test('GETs /health and is true on 200', () async {
      final rec = _Recorder(() => _json({'status': 'ok'}));
      final ai = AiClient(baseUrl: _base, apiKey: '', httpClient: rec.client);

      expect(await ai.ping(), isTrue);
      expect(rec.request.method, 'GET');
      expect(rec.request.url.toString(), '$_base/health');
    });

    test('is false for a non-200 status', () async {
      final rec = _Recorder(() => _json({}, 500));
      final ai = AiClient(baseUrl: _base, apiKey: '', httpClient: rec.client);

      expect(await ai.ping(), isFalse);
    });

    test('treats any other 2xx as false (only 200 counts)', () async {
      final rec = _Recorder(() => _json({}, 204));
      final ai = AiClient(baseUrl: _base, apiKey: '', httpClient: rec.client);

      expect(await ai.ping(), isFalse);
    });

    test('is false when the transport throws', () async {
      final ai = AiClient(
        baseUrl: _base,
        apiKey: '',
        httpClient: MockClient((_) async => throw http.ClientException('down')),
      );

      expect(await ai.ping(), isFalse);
    });

    testWidgets('is false when there is no answer within 5 seconds', (
      tester,
    ) async {
      final ai = AiClient(
        baseUrl: _base,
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

    test('sends X-API-Key when a key is set', () async {
      final rec = _Recorder(() => _json({}));
      final ai = AiClient(baseUrl: _base, apiKey: 'k1', httpClient: rec.client);

      await ai.ping();
      expect(rec.request.headers['X-API-Key'], 'k1');
    });
  });

  group('X-API-Key header', () {
    test('is absent on every call when the key is empty', () async {
      final rec = _Recorder(() => _json({'ok': true}));
      final ai = AiClient(baseUrl: _base, apiKey: '', httpClient: rec.client);

      await ai.ping();
      expect(rec.request.headers.containsKey('X-API-Key'), isFalse);

      await ai.predict(spermConcentration: 1, viscosity: 1, phLevel: 7);
      expect(rec.request.headers.containsKey('X-API-Key'), isFalse);

      await rec.scoped(() => ai.detectPh(_image()));
      expect(rec.request.headers.containsKey('X-API-Key'), isFalse);

      await rec.scoped(() => ai.spermCount(_image()));
      expect(rec.request.headers.containsKey('X-API-Key'), isFalse);
    });

    test('is sent on predict and both uploads when a key is set', () async {
      final rec = _Recorder(() => _json({'ok': true}));
      final ai = AiClient(
        baseUrl: _base,
        apiKey: 'secret',
        httpClient: rec.client,
      );

      await ai.predict(spermConcentration: 1, viscosity: 1, phLevel: 7);
      expect(rec.request.headers['X-API-Key'], 'secret');

      await rec.scoped(() => ai.detectPh(_image()));
      expect(rec.request.headers['X-API-Key'], 'secret');

      await rec.scoped(() => ai.spermCount(_image()));
      expect(rec.request.headers['X-API-Key'], 'secret');
    });
  });

  group('predict', () {
    test(
      'POSTs JSON to /zmen-pro/predict/ and returns the decoded map',
      () async {
        final rec = _Recorder(() => _json({'label': 'Normal', 'score': 0.9}));
        final ai = AiClient(baseUrl: _base, apiKey: '', httpClient: rec.client);

        final result = await ai.predict(
          spermConcentration: 42.5,
          viscosity: 2,
          phLevel: 7.4,
        );

        expect(rec.request.method, 'POST');
        expect(rec.request.url.toString(), '$_base/zmen-pro/predict/');
        expect(
          rec.request.headers['Content-Type'],
          startsWith('application/json'),
        );
        expect(jsonDecode(rec.body), {
          'sperm_concentration': 42.5,
          'viscosity': 2,
          'ph_level': 7.4,
        });
        expect(result, {'label': 'Normal', 'score': 0.9});
      },
    );

    testWidgets('has no timeout: a hung request stays pending', (tester) async {
      final ai = AiClient(
        baseUrl: _base,
        apiKey: '',
        httpClient: MockClient((_) => Completer<http.Response>().future),
      );
      var done = false;
      ai
          .predict(spermConcentration: 1, viscosity: 1, phLevel: 7)
          .then(
            (_) => done = true,
            onError: (_) {
              done = true;
            },
          );

      await tester.pump(const Duration(minutes: 10));
      expect(done, isFalse);
    });

    test('lets a transport exception propagate unwrapped', () async {
      final ai = AiClient(
        baseUrl: _base,
        apiKey: '',
        httpClient: MockClient((_) async => throw http.ClientException('down')),
      );

      final error = await _errorOf(
        () => ai.predict(spermConcentration: 1, viscosity: 1, phLevel: 7),
      );
      expect(error, isA<http.ClientException>());
      expect(error, isNot(isA<AiClientException>()));
    });
  });

  group('image uploads', () {
    final cases =
        <
          String,
          (String, Future<Map<String, dynamic>> Function(AiClient, XFile))
        >{
          'detectPh': ('/zmen-pro/detect-ph/', (c, f) => c.detectPh(f)),
          'spermCount': ('/zmen-pro/sperm-count/', (c, f) => c.spermCount(f)),
        };

    for (final entry in cases.entries) {
      final (path, call) = entry.value;

      test('${entry.key} POSTs one multipart "file" part to $path', () async {
        final rec = _Recorder(() => _json({'value': 7.0}));
        final ai = AiClient(baseUrl: _base, apiKey: '', httpClient: rec.client);

        final result = await rec.scoped(
          () => call(ai, _imageFile('strip.png')),
        );

        expect(rec.request.method, 'POST');
        expect(rec.request.url.toString(), '$_base$path');
        expect(
          rec.request.headers['content-type'],
          matches(r'^multipart/form-data; boundary=.+'),
        );
        expect(rec.request, isA<http.MultipartRequest>());
        expect(rec.body, contains('name="file"'));
        expect(rec.body, contains('filename="strip.png"'));
        expect(rec.body.split('content-disposition:'), hasLength(2));
        expect(rec.body, contains('\u0001\u0002\u0003\u0004'));
        expect(result, {'value': 7.0});
      });

      test(
        '${entry.key} falls back to upload.jpg when the image has no name',
        () async {
          final rec = _Recorder(() => _json({}));
          final ai = AiClient(
            baseUrl: _base,
            apiKey: '',
            httpClient: rec.client,
          );

          await rec.scoped(() => call(ai, _image()));

          expect(rec.body, contains('filename="upload.jpg"'));
        },
      );
    }

    testWidgets('a hung upload throws the "took too long" error after 60s', (
      tester,
    ) async {
      final hung = MockClient.streaming(
        (_, _) => Completer<http.StreamedResponse>().future,
      );
      final ai = AiClient(baseUrl: _base, apiKey: '', httpClient: hung);
      Object? error;
      http
          .runWithClient(() => ai.detectPh(_image()), () => hung)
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
      expect(
        (error as AiClientException).message,
        'The AI server took too long to respond. It may be waking up from '
        'sleep — try again in a moment.',
      );
    });

    test('a transport exception during upload propagates unwrapped', () async {
      final failing = MockClient.streaming(
        (_, _) async => throw http.ClientException('down'),
      );
      final ai = AiClient(baseUrl: _base, apiKey: '', httpClient: failing);

      final error = await _errorOf(
        () => http.runWithClient(() => ai.spermCount(_image()), () => failing),
      );
      expect(error, isA<http.ClientException>());
    });

    test('uploads go through the injected httpClient, not the ambient one '
        '(ELE-74)', () async {
      // Before ELE-74 uploads used the ambient client (the old "known quirk").
      final injected = _Recorder(() => _json({'via': 'injected'}));
      var ambientCalls = 0;
      final ambient = MockClient.streaming((_, _) async {
        ambientCalls++;
        throw StateError('ambient client used');
      });
      final ai = AiClient(
        baseUrl: _base,
        apiKey: '',
        httpClient: injected.client,
      );

      final upload = await http.runWithClient(
        () => ai.detectPh(_image()),
        () => ambient,
      );
      expect(upload, {'via': 'injected'});
      expect(injected.request, isA<http.MultipartRequest>());
      expect(ambientCalls, 0);

      final predict = await ai.predict(
        spermConcentration: 1,
        viscosity: 1,
        phLevel: 7,
      );
      expect(predict, {'via': 'injected'});
    });
  });

  group('error mapping (shared by predict and uploads)', () {
    Future<Object?> predictError(http.Response Function() respond) {
      final rec = _Recorder(respond);
      final ai = AiClient(baseUrl: _base, apiKey: '', httpClient: rec.client);
      return _errorOf(
        () => ai.predict(spermConcentration: 1, viscosity: 1, phLevel: 7),
      );
    }

    Future<Object?> uploadError(http.Response Function() respond) {
      final rec = _Recorder(respond);
      final ai = AiClient(baseUrl: _base, apiKey: '', httpClient: rec.client);
      return _errorOf(() => rec.scoped(() => ai.detectPh(_image())));
    }

    test('status >= 400 with a string detail throws that detail', () async {
      for (final status in [400, 401, 422, 500, 503]) {
        final error = await predictError(
          () => _json({'detail': 'nope'}, status),
        );
        expect(error, isA<AiClientException>(), reason: 'status $status');
        expect((error as AiClientException).message, 'nope');
      }
      final upload = await uploadError(() => _json({'detail': 'bad'}, 413));
      expect((upload as AiClientException).message, 'bad');
    });

    test('a non-string detail is stringified', () async {
      final error = await predictError(
        () => _json({
          'detail': [
            {'msg': 'x'},
          ],
        }, 422),
      );
      expect((error as AiClientException).message, '[{msg: x}]');
    });

    test('status >= 400 without detail gives "Request failed."', () async {
      final error = await predictError(() => _json({'other': 1}, 500));
      expect((error as AiClientException).message, 'Request failed.');
    });

    test('a null detail also gives "Request failed."', () async {
      final error = await predictError(() => _json({'detail': null}, 500));
      expect((error as AiClientException).message, 'Request failed.');
    });

    test('399 is still success, 400 is the first error', () async {
      final ok = _Recorder(() => _json({'a': 1}, 399));
      final ai = AiClient(baseUrl: _base, apiKey: '', httpClient: ok.client);
      expect(
        await ai.predict(spermConcentration: 1, viscosity: 1, phLevel: 7),
        {'a': 1},
      );
      expect(
        await predictError(() => _json({}, 400)),
        isA<AiClientException>(),
      );
    });

    test('a non-JSON body gives "Unexpected server response."', () async {
      final error = await predictError(() => http.Response('<html>', 200));
      expect(
        (error as AiClientException).message,
        'Unexpected server response.',
      );
    });

    test('a JSON body that is not an object gives the same message', () async {
      final error = await predictError(() => _json([1, 2], 200));
      expect(
        (error as AiClientException).message,
        'Unexpected server response.',
      );
    });

    test('an error status with a non-JSON body: decode failure wins', () async {
      final error = await predictError(() => http.Response('Bad Gateway', 502));
      expect(
        (error as AiClientException).message,
        'Unexpected server response.',
      );
    });

    test('uploads map errors the same way', () async {
      final error = await uploadError(() => http.Response('oops', 200));
      expect(
        (error as AiClientException).message,
        'Unexpected server response.',
      );
    });

    test('AiClientException.toString is the message', () {
      expect(AiClientException('boom').toString(), 'boom');
    });
  });

  group('uploads use the injected httpClient (ELE-74)', () {
    final cases =
        <
          String,
          (String, Future<Map<String, dynamic>> Function(AiClient, XFile))
        >{
          'detectPh': ('/zmen-pro/detect-ph/', (c, f) => c.detectPh(f)),
          'spermCount': ('/zmen-pro/sperm-count/', (c, f) => c.spermCount(f)),
        };

    for (final entry in cases.entries) {
      final (path, call) = entry.value;

      test('${entry.key} sends its multipart request via the injected client '
          'only', () async {
        final rec = _Recorder(() => _json({'value': 7.0}));
        final ai = AiClient(baseUrl: _base, apiKey: '', httpClient: rec.client);
        final ambient = MockClient.streaming(
          (_, _) async => throw StateError('ambient client used'),
        );

        final result = await http.runWithClient(
          () => call(ai, _imageFile('strip.png')),
          () => ambient,
        );

        expect(rec.request, isA<http.MultipartRequest>());
        expect(rec.request.method, 'POST');
        expect(rec.request.url.path, path);
        expect(
          rec.request.headers['content-type'],
          matches(r'^multipart/form-data; boundary=.+'),
        );
        expect(rec.body, contains('name="file"'));
        expect(rec.body, contains('filename="strip.png"'));
        expect(result, {'value': 7.0});
      });

      test(
        '${entry.key} falls back to upload.jpg via the injected client',
        () async {
          final rec = _Recorder(() => _json({}));
          final ai = AiClient(
            baseUrl: _base,
            apiKey: '',
            httpClient: rec.client,
          );
          final ambient = MockClient.streaming(
            (_, _) async => throw StateError('ambient client used'),
          );

          await http.runWithClient(() => call(ai, _image()), () => ambient);

          expect(rec.body, contains('filename="upload.jpg"'));
        },
      );
    }
  });

  group('baseUrl normalisation (ELE-132)', () {
    // AI_SERVER_URL is user-supplied; "https://host/" used to build
    // "https://host//health", which the server does not route.
    const forms = [_base, '$_base/', '$_base//', '  $_base/  ', '$_base/\n'];

    Future<List<String>> requestedUris(String baseUrl) async {
      final rec = _Recorder(() => _json({'ok': true}));
      final ai = AiClient(baseUrl: baseUrl, apiKey: '', httpClient: rec.client);
      final uris = <String>[];

      await ai.ping();
      uris.add(rec.request.url.toString());
      await ai.predict(spermConcentration: 1, viscosity: 1, phLevel: 7);
      uris.add(rec.request.url.toString());
      await ai.detectPh(_image());
      uris.add(rec.request.url.toString());
      await ai.spermCount(_image());
      uris.add(rec.request.url.toString());
      return uris;
    }

    for (final form in forms) {
      test('${jsonEncode(form)} requests the same URIs as "$_base"', () async {
        expect(await requestedUris(form), [
          '$_base/health',
          '$_base/zmen-pro/predict/',
          '$_base/zmen-pro/detect-ph/',
          '$_base/zmen-pro/sperm-count/',
        ]);
      });
    }

    test('an empty base URL builds the same relative URIs as before', () async {
      expect(await requestedUris(''), [
        '/health',
        '/zmen-pro/predict/',
        '/zmen-pro/detect-ph/',
        '/zmen-pro/sperm-count/',
      ]);
    });
  });
}

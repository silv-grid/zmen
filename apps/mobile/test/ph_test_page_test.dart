import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/services/ai_client.dart';
import 'package:zmen_mobile/features/test/presentation/ph_test_page.dart';

const _pickerChannel = MethodChannel('plugins.flutter.io/image_picker');

// A valid 1x1 PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

late File _file;
final _requests = <String>[];

/// AiClient.detectPh uploads through MultipartRequest.send(), which ignores
/// the injected http client, so the upload step is overridden here.
class _FakeAiClient extends AiClient {
  _FakeAiClient(this._detect)
    : super(
        baseUrl: 'http://ai.test',
        httpClient: MockClient((http.Request request) async {
          _requests.add(request.url.path);
          return http.Response('{}', 200);
        }),
      );

  final Map<String, dynamic> Function() _detect;

  @override
  Future<Map<String, dynamic>> detectPh(XFile image) async {
    _requests.add('/zmen-pro/detect-ph/');
    return _detect();
  }
}

AiClient _client({Map<String, dynamic>? body, String? error}) {
  return _FakeAiClient(() {
    if (error != null) throw AiClientException(error);
    return body ?? {'ph_level': 7.4};
  });
}

/// [onPick] receives the requested source index (0 camera, 1 gallery).
void _stubPicker(Future<Object?> Function(int source) onPick) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_pickerChannel, (call) {
        if (call.method == 'pickImage') {
          return onPick(call.arguments['source'] as int);
        }
        return Future.value(null);
      });
}

Future<void> _pump(WidgetTester tester, AiClient client) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: PhTestPage(client: client),
    ),
  );
  await tester.pump();
}

Future<void> _tapAsync(WidgetTester tester, Finder finder) async {
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });
  await tester.pump();
}

void main() {
  setUpAll(() {
    _file = File('${Directory.systemTemp.path}/ph_test_page_test.png')
      ..writeAsBytesSync(_png);
  });

  setUp(_requests.clear);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pickerChannel, null);
  });

  testWidgets('shows the Phase 1 layout and wakes the AI server', (
    tester,
  ) async {
    await _pump(tester, _client());

    expect(find.text('pH Strip Scan'), findsOneWidget);
    expect(find.text('Capture'), findsOneWidget);
    expect(find.text('Card Guide Help'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    // One of three progress segments is done.
    final done = tester
        .widgetList<AnimatedContainer>(
          find.byWidgetPredicate(
            (w) =>
                w is AnimatedContainer &&
                (w.key as ValueKey?)?.value.toString().startsWith(
                      'phase-segment',
                    ) ==
                    true,
          ),
        )
        .where(
          (c) => (c.decoration as BoxDecoration).color == AppColors.primary,
        );
    expect(done.length, 1);
    // No flash toggle: image_picker has no flash control.
    expect(find.byTooltip('Flash'), findsNothing);
    expect(_requests, contains('/health'));
  });

  testWidgets('instruction card is near-square and Card Guide Help is slim', (
    tester,
  ) async {
    await _pump(tester, _client());

    final card = tester.widget<DecoratedBox>(
      find
          .ancestor(
            of: find.text('pH Strip Scan'),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final radius = (card.decoration as BoxDecoration).borderRadius;
    expect(radius, BorderRadius.circular(4));

    await tester.ensureVisible(find.text('Card Guide Help'));
    await tester.pump();
    final button = find.ancestor(
      of: find.text('Card Guide Help'),
      matching: find.byType(TextButton),
    );
    expect(tester.getSize(button).height, 40);
    expect(tester.getSize(button).width, 393 - 2 * 20 - 2 * 4);
  });

  testWidgets('close asks before exiting and Keep testing stays', (
    tester,
  ) async {
    await _pump(tester, _client());

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Exit the test?'), findsOneWidget);

    await tester.tap(find.text('Keep testing'));
    await tester.pumpAndSettle();
    expect(find.text('Exit the test?'), findsNothing);
    expect(find.text('pH Strip Scan'), findsOneWidget);
  });

  testWidgets('Card Guide Help opens the guide sheet', (tester) async {
    await _pump(tester, _client());

    // The test font is taller than the design font, so scroll it into view.
    await tester.ensureVisible(find.text('Card Guide Help'));
    await tester.pump();
    await tester.tap(find.text('Card Guide Help'));
    await tester.pumpAndSettle();
    expect(find.text('Card Guide'), findsOneWidget);
  });

  testWidgets('capture shows the photo, then Continue reports a server error '
      'and can be retried', (tester) async {
    _stubPicker((_) async => _file.path);
    await _pump(tester, _client(error: 'Bad strip'));

    await _tapAsync(tester, find.text('Capture'));
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('Retake Photo'), findsOneWidget);

    await _tapAsync(tester, find.text('Continue'));
    expect(find.text('Bad strip'), findsOneWidget);
    // Retry stays available.
    expect(find.text('Continue'), findsOneWidget);
    expect(_requests, contains('/zmen-pro/detect-ph/'));
  });

  testWidgets('an unreadable pH value shows the retake message', (
    tester,
  ) async {
    _stubPicker((_) async => _file.path);
    await _pump(tester, _client(body: {'ph_level': 'n/a'}));

    await _tapAsync(tester, find.text('Capture'));
    await _tapAsync(tester, find.text('Continue'));
    expect(find.textContaining('Could not read a pH value'), findsOneWidget);
  });

  testWidgets('camera denied shows the explanation and a gallery fallback', (
    tester,
  ) async {
    final sources = <int>[];
    _stubPicker((source) async {
      sources.add(source);
      if (source == 0) {
        throw PlatformException(code: 'camera_access_denied');
      }
      return _file.path;
    });
    await _pump(tester, _client());

    await _tapAsync(tester, find.text('Capture'));
    expect(find.textContaining('Camera access is off'), findsOneWidget);
    expect(find.text('Choose from gallery'), findsOneWidget);

    await _tapAsync(tester, find.text('Choose from gallery'));
    expect(sources, [0, 1]);
    expect(find.byType(Image), findsOneWidget);
    expect(find.textContaining('Camera access is off'), findsNothing);
  });

  testWidgets('another picker failure shows a generic error', (tester) async {
    _stubPicker((_) async => throw PlatformException(code: 'boom'));
    await _pump(tester, _client());

    await _tapAsync(tester, find.text('Capture'));
    expect(find.textContaining('Could not open the camera'), findsOneWidget);
    expect(find.textContaining('Camera access is off'), findsNothing);
  });
}

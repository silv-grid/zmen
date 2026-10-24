import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/services/ai_client.dart';
import 'package:zmen_mobile/features/test/presentation/ph_test_page.dart';
import 'package:zmen_mobile/features/test/presentation/semen_test_page.dart';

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

Future<void> _pump(
  WidgetTester tester,
  AiClient client, {
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: PhTestPage(client: client),
    ),
  );
  await tester.pump();
}

Future<void> _tapAsync(WidgetTester tester, Finder finder) async {
  // The test font is taller than the design font, so buttons can fall below
  // the 852 dp frame.
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });
  await tester.pump();
}

/// Holds detectPh open until [done] completes, to observe the loading state.
class _SlowAiClient extends AiClient {
  _SlowAiClient()
    : super(
        baseUrl: 'http://ai.test',
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );

  final done = Completer<Map<String, dynamic>>();

  @override
  Future<Map<String, dynamic>> detectPh(XFile image) => done.future;
}

/// Pumps the page one route above a root page, so leaving the flow is visible.
Future<void> _pumpPushed(WidgetTester tester, AiClient client) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => PhTestPage(client: client)),
            ),
            child: const Text('root'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('root'));
  await tester.pumpAndSettle();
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
    // ELE-107: a floating notice, and the photo and Continue stay.
    expect(
      find.descendant(
        of: find.byKey(const Key('app-notice-error')),
        matching: find.textContaining('Could not read a pH value'),
      ),
      findsOneWidget,
    );
    expect(find.text('Continue'), findsOneWidget);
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
    expect(find.text('Gallery'), findsOneWidget);

    await _tapAsync(tester, find.text('Gallery'));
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

  testWidgets('Exit in the confirmation leaves the flow back to the root', (
    tester,
  ) async {
    await _pumpPushed(tester, _client());
    expect(find.text('pH Strip Scan'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exit'));
    await tester.pumpAndSettle();

    expect(find.byType(PhTestPage), findsNothing);
    expect(find.text('root'), findsOneWidget);
  });

  group('Retake and Gallery with a photo', () {
    Finder buttonFor(String label) => find.byWidgetPredicate(
      (w) =>
          (w is TonalButton && w.label == label) ||
          (w is PrimaryButton && w.label == label),
    );

    VoidCallback? onPressed(WidgetTester tester, String label) {
      final w = tester.widget(buttonFor(label));
      return w is TonalButton ? w.onPressed : (w as PrimaryButton).onPressed;
    }

    /// Camera (source 0) is denied when [denyCamera] returns true; both
    /// sources otherwise return the photo. [sources] records each request.
    void stub(List<int> sources, {bool Function()? denyCamera}) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_pickerChannel, (call) async {
            if (call.method != 'pickImage') return null;
            final source = call.arguments['source'] as int;
            sources.add(source);
            if (source == 0 && (denyCamera?.call() ?? false)) {
              throw PlatformException(code: 'camera_access_denied');
            }
            return _file.path;
          });
    }

    testWidgets('sit in one row below Continue, one Gallery, read once', (
      tester,
    ) async {
      stub([]);
      await _pump(tester, _client());
      await _tapAsync(tester, find.text('Capture'));

      expect(find.text('Gallery'), findsOneWidget);
      expect(find.bySemanticsLabel('Choose from gallery'), findsOneWidget);
      final retake = tester.getCenter(find.text('Retake Photo'));
      final gallery = tester.getCenter(find.text('Gallery'));
      expect(retake.dy, closeTo(gallery.dy, 1));
      expect(retake.dx, lessThan(gallery.dx));
      expect(tester.getCenter(find.text('Continue')).dy, lessThan(retake.dy));
      expect(find.text('Capture'), findsNothing);
      expect(find.text('Card Guide Help'), findsNothing);
    });

    testWidgets('Gallery re-picks from the gallery, Retake from the camera', (
      tester,
    ) async {
      final sources = <int>[];
      stub(sources);
      await _pump(tester, _client());
      await _tapAsync(tester, find.text('Capture'));

      await _tapAsync(tester, find.text('Gallery'));
      await _tapAsync(tester, find.text('Retake Photo'));

      expect(sources, [0, 1, 0]);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Gallery'), findsOneWidget);
    });

    testWidgets('a cancelled Retake keeps the photo', (tester) async {
      var cancel = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_pickerChannel, (call) async {
            if (call.method != 'pickImage') return null;
            return cancel ? null : _file.path;
          });
      await _pump(tester, _client());
      await _tapAsync(tester, find.text('Capture'));

      cancel = true;
      await _tapAsync(tester, find.text('Retake Photo'));

      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
    });

    testWidgets('Retake with the camera denied clears the photo and shows the '
        'panel with Capture and Gallery', (tester) async {
      var deny = false;
      stub([], denyCamera: () => deny);
      await _pump(tester, _client());
      await _tapAsync(tester, find.text('Capture'));

      deny = true;
      await _tapAsync(tester, find.text('Retake Photo'));

      expect(find.byType(Image), findsNothing);
      expect(find.textContaining('Camera access is off'), findsOneWidget);
      expect(find.text('Continue'), findsNothing);
      expect(find.text('Retake Photo'), findsNothing);
      expect(find.text('Capture'), findsOneWidget);
      expect(find.text('Gallery'), findsOneWidget);
      expect(onPressed(tester, 'Gallery'), isNotNull);
    });

    testWidgets('both are inert while a pick is open', (tester) async {
      final pending = Completer<String?>();
      var first = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_pickerChannel, (call) async {
            if (call.method != 'pickImage') return null;
            if (first) {
              first = false;
              return _file.path;
            }
            return pending.future;
          });
      await _pump(tester, _client());
      await _tapAsync(tester, find.text('Capture'));

      await _tapAsync(tester, find.text('Retake Photo'));
      expect(onPressed(tester, 'Retake Photo'), isNull);
      expect(onPressed(tester, 'Gallery'), isNull);

      pending.complete(null);
      await tester.pump();
      await tester.pump();
      expect(onPressed(tester, 'Retake Photo'), isNotNull);
      expect(onPressed(tester, 'Gallery'), isNotNull);
    });

    testWidgets('stack full width above text scale 1.3', (tester) async {
      stub([]);
      await _pump(tester, _client(), textScale: 1.5);
      await _tapAsync(tester, find.text('Capture'));

      final retake = tester.getRect(buttonFor('Retake Photo'));
      final gallery = tester.getRect(buttonFor('Gallery'));
      expect(retake.bottom, lessThanOrEqualTo(gallery.top));
      expect(retake.width, closeTo(gallery.width, 1));
      expect(find.text('Gallery'), findsOneWidget);
    });
  });

  testWidgets('with no photo there is no Continue, only Capture', (
    tester,
  ) async {
    await _pump(tester, _client());

    expect(find.text('Continue'), findsNothing);
    expect(find.text('Retake Photo'), findsNothing);
    expect(find.text('Capture'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('a cancelled picker leaves the empty state without an error', (
    tester,
  ) async {
    _stubPicker((_) async => null);
    await _pump(tester, _client());

    await _tapAsync(tester, find.text('Capture'));

    expect(find.byType(Image), findsNothing);
    expect(find.text('Capture'), findsOneWidget);
    expect(find.textContaining('Could not'), findsNothing);
    expect(find.textContaining('Camera access is off'), findsNothing);
  });

  testWidgets('a readable pH hands the value to the semen phase', (
    tester,
  ) async {
    _stubPicker((_) async => _file.path);
    await _pump(tester, _client(body: {'ph_level': 7.8}));

    await _tapAsync(tester, find.text('Capture'));
    await _tapAsync(tester, find.text('Continue'));
    await tester.pumpAndSettle();

    final next = tester.widget<SemenTestPage>(find.byType(SemenTestPage));
    expect(next.flowState.phLevel, 7.8);
    expect(next.flowState.phImage?.path, _file.path);
  });

  testWidgets('while analysing, Continue shows a spinner and Retake is off', (
    tester,
  ) async {
    _stubPicker((_) async => _file.path);
    final slow = _SlowAiClient();
    await _pump(tester, slow);

    await _tapAsync(tester, find.text('Capture'));
    await _tapAsync(tester, find.text('Continue'));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Continue'), findsNothing);
    expect(
      tester.widget<TonalButton>(find.byType(TonalButton)).onPressed,
      isNull,
    );

    slow.done.complete({'ph_level': 7.4});
    await tester.pumpAndSettle();
    expect(find.byType(SemenTestPage), findsOneWidget);
  });
}

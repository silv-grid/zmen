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
import 'package:zmen_mobile/features/test/domain/test_flow_state.dart';
import 'package:zmen_mobile/features/test/presentation/semen_test_page.dart';
import 'package:zmen_mobile/features/test/presentation/viscosity_test_page.dart';

const _pickerChannel = MethodChannel('plugins.flutter.io/image_picker');

// A valid 1x1 PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

late File _file;
var _spermCountCalls = 0;

/// AiClient.spermCount uploads through MultipartRequest.send(), which ignores
/// the injected http client, so the upload step is overridden here.
class _FakeAiClient extends AiClient {
  _FakeAiClient(this._count)
    : super(
        baseUrl: 'http://ai.test',
        httpClient: MockClient(
          (http.Request request) async => http.Response('{}', 200),
        ),
      );

  final Map<String, dynamic> Function() _count;

  @override
  Future<Map<String, dynamic>> spermCount(XFile image) async {
    _spermCountCalls++;
    return _count();
  }
}

AiClient _client({Map<String, dynamic>? body, String? error}) {
  return _FakeAiClient(() {
    if (error != null) throw AiClientException(error);
    return body ?? {'concentration': 42.5};
  });
}

void _stubPicker() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_pickerChannel, (call) {
        if (call.method == 'pickImage') return Future.value(_file.path);
        return Future.value(null);
      });
}

final _incoming = TestFlowState(phLevel: 7.4);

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
      home: SemenTestPage(flowState: _incoming, client: client),
    ),
  );
  await tester.pump();
}

Future<void> _tapAsync(WidgetTester tester, Finder finder) async {
  // The test font is taller than the design font, so the longer Phase 2 copy
  // can push the buttons below the 852 dp frame.
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });
  await tester.pump();
}

int _doneSegments(WidgetTester tester) => tester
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
    .where((c) => (c.decoration as BoxDecoration).color == AppColors.primary)
    .length;

/// Holds spermCount open until [done] completes, to observe the loading state.
class _SlowAiClient extends AiClient {
  _SlowAiClient()
    : super(
        baseUrl: 'http://ai.test',
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );

  final done = Completer<Map<String, dynamic>>();

  @override
  Future<Map<String, dynamic>> spermCount(XFile image) => done.future;
}

void main() {
  setUpAll(() {
    _file = File('${Directory.systemTemp.path}/semen_test_page_test.png')
      ..writeAsBytesSync(_png);
  });

  setUp(() => _spermCountCalls = 0);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pickerChannel, null);
  });

  testWidgets('shows the Phase 2 layout with two segments done', (
    tester,
  ) async {
    await _pump(tester, _client());

    expect(find.text('Semen Image Processing'), findsOneWidget);
    expect(find.text('Capture'), findsOneWidget);
    expect(find.text('Card Guide Help'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(_doneSegments(tester), 2);
    expect(find.byTooltip('Flash'), findsNothing);
  });

  testWidgets('Card Guide Help keeps the notes and the guide link', (
    tester,
  ) async {
    await _pump(tester, _client());

    await tester.ensureVisible(find.text('Card Guide Help'));
    await tester.pump();
    await tester.tap(find.text('Card Guide Help'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Attach your USB Digital Microscope'),
      findsOneWidget,
    );
    // ELE-138: a link to the Help & Testing Guide replaces the video line.
    expect(find.text('Read the sample photo guide'), findsOneWidget);
    // The pH card guide copy does not belong on this phase.
    expect(find.textContaining('calibration card'), findsNothing);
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
    expect(find.text('Semen Image Processing'), findsOneWidget);
  });

  testWidgets('Continue sends the photo to the sperm-count call and hands '
      'the result to the viscosity phase', (tester) async {
    _stubPicker();
    await _pump(tester, _client(body: {'concentration': 42.5}));

    await _tapAsync(tester, find.text('Capture'));
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Retake Photo'), findsOneWidget);

    await _tapAsync(tester, find.text('Continue'));
    await tester.pumpAndSettle();

    expect(_spermCountCalls, 1);
    final next = tester.widget<ViscosityTestPage>(
      find.byType(ViscosityTestPage),
    );
    expect(next.flowState.phLevel, 7.4);
    expect(next.flowState.spermConcentration, 42.5);
    expect(next.flowState.semenImage?.path, _file.path);
  });

  testWidgets('a missing concentration shows the existing error and stays', (
    tester,
  ) async {
    _stubPicker();
    await _pump(tester, _client(body: {}));

    await _tapAsync(tester, find.text('Capture'));
    await _tapAsync(tester, find.text('Continue'));

    expect(
      find.text('Could not estimate a concentration from that image.'),
      findsOneWidget,
    );
    expect(find.byType(ViscosityTestPage), findsNothing);
    expect(find.text('Continue'), findsOneWidget);
    // ELE-107: shown as a floating notice, not red text under the viewport.
    expect(find.byKey(const Key('app-notice-error')), findsOneWidget);
  });

  testWidgets('a server error is shown and Continue stays available', (
    tester,
  ) async {
    _stubPicker();
    await _pump(tester, _client(error: 'Server asleep'));

    await _tapAsync(tester, find.text('Capture'));
    await _tapAsync(tester, find.text('Continue'));

    expect(find.text('Server asleep'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.byType(ViscosityTestPage), findsNothing);
  });

  testWidgets('Exit in the confirmation leaves the flow back to the root', (
    tester,
  ) async {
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
                MaterialPageRoute(
                  builder: (_) =>
                      SemenTestPage(flowState: _incoming, client: _client()),
                ),
              ),
              child: const Text('root'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('root'));
    await tester.pumpAndSettle();
    expect(find.text('Semen Image Processing'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exit'));
    await tester.pumpAndSettle();

    expect(find.byType(SemenTestPage), findsNothing);
    expect(find.text('root'), findsOneWidget);
  });

  testWidgets('with no photo there is no Continue, only Capture', (
    tester,
  ) async {
    await _pump(tester, _client());

    expect(find.text('Continue'), findsNothing);
    expect(find.text('Retake Photo'), findsNothing);
    expect(find.text('Capture'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(_spermCountCalls, 0);
  });

  testWidgets('while analysing, Continue shows a spinner and Retake is off', (
    tester,
  ) async {
    _stubPicker();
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

    slow.done.complete({'concentration': 10.0});
    await tester.pumpAndSettle();
    expect(find.byType(ViscosityTestPage), findsOneWidget);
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

  group('camera permission denied', () {
    const denied = 'camera_access_denied';

    /// Camera (source 0) throws [cameraCode]; the gallery (source 1) returns
    /// [gallery].
    void stubCamera({String cameraCode = denied, String? gallery}) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_pickerChannel, (call) async {
            if (call.method != 'pickImage') return null;
            if (call.arguments['source'] == 0) {
              throw PlatformException(code: cameraCode);
            }
            return gallery;
          });
    }

    testWidgets('shows the explanation and a gallery fallback', (tester) async {
      stubCamera();
      await _pump(tester, _client());

      await _tapAsync(tester, find.text('Capture'));

      expect(find.textContaining('Camera access is off'), findsOneWidget);
      expect(find.text('Gallery'), findsOneWidget);
      expect(find.textContaining('Could not open the camera'), findsNothing);
      expect(find.text('Continue'), findsNothing);
    });

    testWidgets('choosing from the gallery shows the photo and Continue', (
      tester,
    ) async {
      stubCamera(gallery: _file.path);
      await _pump(tester, _client());
      await _tapAsync(tester, find.text('Capture'));

      await _tapAsync(tester, find.text('Gallery'));

      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
      expect(find.text('Gallery'), findsOneWidget);
      expect(find.textContaining('Camera access is off'), findsNothing);
    });

    testWidgets(
      'a cancelled gallery returns to the empty state without an error',
      (tester) async {
        stubCamera();
        await _pump(tester, _client());
        await _tapAsync(tester, find.text('Capture'));

        await _tapAsync(tester, find.text('Gallery'));

        expect(find.textContaining('Camera access is off'), findsNothing);
        expect(find.textContaining('Could not open the camera'), findsNothing);
        expect(find.byType(Image), findsNothing);
        expect(find.text('Capture'), findsOneWidget);
      },
    );

    testWidgets('another picker failure shows the generic error', (
      tester,
    ) async {
      stubCamera(cameraCode: 'camera_unavailable');
      await _pump(tester, _client());

      await _tapAsync(tester, find.text('Capture'));

      expect(find.textContaining('Could not open the camera'), findsOneWidget);
      // ELE-96: Gallery is always beside Capture, also after another failure.
      expect(find.text('Gallery'), findsOneWidget);
      expect(find.textContaining('Camera access is off'), findsNothing);
    });

    testWidgets('a successful retry clears the denied state', (tester) async {
      var allowed = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_pickerChannel, (call) async {
            if (call.method != 'pickImage') return null;
            if (!allowed) throw PlatformException(code: denied);
            return _file.path;
          });
      await _pump(tester, _client());
      await _tapAsync(tester, find.text('Capture'));
      expect(find.text('Gallery'), findsOneWidget);

      allowed = true;
      await _tapAsync(tester, find.text('Capture'));

      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Gallery'), findsOneWidget);
    });

    testWidgets('denied then gallery then Continue keeps the same call and '
        'hand-off', (tester) async {
      stubCamera(gallery: _file.path);
      await _pump(tester, _client(body: {'concentration': 42.5}));
      await _tapAsync(tester, find.text('Capture'));
      await _tapAsync(tester, find.text('Gallery'));

      await _tapAsync(tester, find.text('Continue'));
      await tester.pumpAndSettle();

      expect(_spermCountCalls, 1);
      final next = tester.widget<ViscosityTestPage>(
        find.byType(ViscosityTestPage),
      );
      expect(next.flowState.phLevel, 7.4);
      expect(next.flowState.spermConcentration, 42.5);
      expect(next.flowState.semenImage?.path, _file.path);
    });
  });
}

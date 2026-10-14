// ELE-96: "Gallery" is always beside Capture on the capture phases.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/services/ai_client.dart';
import 'package:zmen_mobile/features/test/domain/test_flow_state.dart';
import 'package:zmen_mobile/features/test/presentation/camera_denied_panel.dart';
import 'package:zmen_mobile/features/test/presentation/ph_test_page.dart';
import 'package:zmen_mobile/features/test/presentation/semen_test_page.dart';

const _pickerChannel = MethodChannel('plugins.flutter.io/image_picker');

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

late File _file;

final _pages = <String, Widget Function()>{
  'Phase 1': () => PhTestPage(client: AiClient()),
  'Phase 2': () =>
      SemenTestPage(flowState: TestFlowState(phLevel: 7.4), client: AiClient()),
};

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  Size size = const Size(393, 852),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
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
      home: page,
    ),
  );
  await tester.pump();
}

Future<void> _tapAsync(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });
  await tester.pump();
}

void _stub(Future<Object?> Function(int source) onPick) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_pickerChannel, (call) {
        if (call.method != 'pickImage') return Future.value(null);
        return onPick(call.arguments['source'] as int);
      });
}

Finder get _galleryButton => find.ancestor(
  of: find.text('Gallery'),
  matching: find.byType(FilledButton),
);

Finder get _captureButton => find.ancestor(
  of: find.text('Capture'),
  matching: find.byType(FilledButton),
);

void main() {
  setUpAll(() {
    _file = File('${Directory.systemTemp.path}/ele96_test.png')
      ..writeAsBytesSync(_png);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pickerChannel, null);
  });

  for (final entry in _pages.entries) {
    group(entry.key, () {
      testWidgets('shows Gallery beside Capture before the camera is asked', (
        tester,
      ) async {
        await _pump(tester, entry.value());

        expect(find.text('Gallery'), findsOneWidget);
        final capture = tester.getRect(_captureButton);
        final gallery = tester.getRect(_galleryButton);
        expect(gallery.left, greaterThanOrEqualTo(capture.right));
        expect(gallery.center.dy, closeTo(capture.center.dy, 0.5));
        expect(gallery.height, greaterThanOrEqualTo(48));
        expect(find.bySemanticsLabel('Choose from gallery'), findsOneWidget);
      });

      testWidgets('tapping Gallery asks the gallery source and shows the '
          'photo', (tester) async {
        final sources = <int>[];
        _stub((source) async {
          sources.add(source);
          return _file.path;
        });
        await _pump(tester, entry.value());

        await _tapAsync(tester, find.text('Gallery'));

        expect(sources, [1]);
        expect(find.byType(Image), findsOneWidget);
        expect(find.text('Continue'), findsOneWidget);
        // ELE-99: Gallery stays, beside Retake Photo.
        expect(find.text('Gallery'), findsOneWidget);
      });

      testWidgets('stays when the camera is denied, and only once', (
        tester,
      ) async {
        _stub((source) async {
          if (source == 0) {
            throw PlatformException(code: 'camera_access_denied');
          }
          return null;
        });
        await _pump(tester, entry.value());

        await _tapAsync(tester, find.text('Capture'));

        expect(find.byType(CameraDeniedPanel), findsOneWidget);
        expect(find.text('Gallery'), findsOneWidget);
        expect(find.text('Choose from gallery'), findsNothing);
        expect(find.byIcon(Icons.photo_library_outlined), findsOneWidget);
        expect(find.textContaining('Gallery below'), findsOneWidget);
      });

      testWidgets('Capture and Gallery are inert while a pick is open', (
        tester,
      ) async {
        final pending = Completer<String?>();
        _stub((_) => pending.future);
        await _pump(tester, entry.value());

        await _tapAsync(tester, find.text('Gallery'));

        expect(tester.widget<FilledButton>(_galleryButton).onPressed, isNull);
        expect(tester.widget<FilledButton>(_captureButton).onPressed, isNull);

        pending.complete(null);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        expect(
          tester.widget<FilledButton>(_galleryButton).onPressed,
          isNotNull,
        );
      });

      testWidgets('360 dp at text scale 2.0 stacks both, no overflow', (
        tester,
      ) async {
        await _pump(
          tester,
          entry.value(),
          size: const Size(360, 800),
          textScale: 2.0,
        );
        await tester.ensureVisible(find.text('Gallery'));
        await tester.pump();

        expect(tester.takeException(), isNull);
        final capture = tester.getRect(_captureButton);
        final gallery = tester.getRect(_galleryButton);
        expect(gallery.top, greaterThanOrEqualTo(capture.bottom));
        expect(capture.height, greaterThanOrEqualTo(48));
        expect(gallery.height, greaterThanOrEqualTo(48));
        expect(gallery.width, capture.width);
      });
    });
  }
}

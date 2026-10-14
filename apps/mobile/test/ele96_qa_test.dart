// ELE-96 QA: "Gallery" beside Capture in every state, no duplicates, inert
// while a pick is open, back after Retake, read once by screen readers.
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

Finder _button(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(FilledButton));

VoidCallback? _onPressed(WidgetTester tester, String label) =>
    tester.widget<FilledButton>(_button(label)).onPressed;

void main() {
  setUpAll(() {
    _file = File('${Directory.systemTemp.path}/ele96_qa_test.png')
      ..writeAsBytesSync(_png);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pickerChannel, null);
  });

  for (final entry in _pages.entries) {
    group(entry.key, () {
      testWidgets('granted: Capture takes the camera, Gallery the gallery, '
          'once each', (tester) async {
        final sources = <int>[];
        _stub((source) async {
          sources.add(source);
          return null;
        });
        await _pump(tester, entry.value());

        await _tapAsync(tester, find.text('Capture'));
        await _tapAsync(tester, find.text('Gallery'));

        expect(sources, [0, 1]);
        expect(find.text('Gallery'), findsOneWidget);
        expect(find.byIcon(Icons.photo_library_outlined), findsOneWidget);
        expect(find.byType(CameraDeniedPanel), findsNothing);
      });

      testWidgets('denied: one gallery action only, and tapping it picks', (
        tester,
      ) async {
        final sources = <int>[];
        _stub((source) async {
          sources.add(source);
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
        expect(find.byType(FilledButton), findsNWidgets(2));
        expect(_onPressed(tester, 'Capture'), isNotNull);

        await _tapAsync(tester, find.text('Gallery'));
        expect(sources, [0, 1]);
      });

      testWidgets('a cancelled pick re-enables both buttons, no error', (
        tester,
      ) async {
        _stub((_) async => null);
        await _pump(tester, entry.value());

        await _tapAsync(tester, find.text('Gallery'));

        expect(_onPressed(tester, 'Gallery'), isNotNull);
        expect(_onPressed(tester, 'Capture'), isNotNull);
        expect(find.textContaining('Could not open'), findsNothing);
      });

      testWidgets('a gallery pick error shows the error and re-enables', (
        tester,
      ) async {
        _stub((_) async => throw PlatformException(code: 'boom'));
        await _pump(tester, entry.value());

        await _tapAsync(tester, find.text('Gallery'));

        expect(
          find.textContaining('Could not open the camera'),
          findsOneWidget,
        );
        expect(find.text('Gallery'), findsOneWidget);
        expect(_onPressed(tester, 'Gallery'), isNotNull);
        expect(_onPressed(tester, 'Capture'), isNotNull);
      });

      testWidgets('Gallery stays with a photo; Retake opens the camera and '
          'a cancel keeps the photo and Gallery', (tester) async {
        final sources = <int>[];
        var cancel = false;
        _stub((source) async {
          sources.add(source);
          return cancel ? null : _file.path;
        });
        await _pump(tester, entry.value());

        await _tapAsync(tester, find.text('Gallery'));
        expect(find.text('Gallery'), findsOneWidget);
        expect(find.text('Capture'), findsNothing);

        cancel = true;
        await _tapAsync(tester, find.text('Retake Photo'));

        expect(sources, [1, 0]);
        expect(find.byType(Image), findsOneWidget);
        expect(find.text('Gallery'), findsOneWidget);
      });

      testWidgets('Retake with the camera denied clears the photo and '
          'shows the panel with Capture and Gallery', (tester) async {
        _stub((source) async {
          if (source == 0) {
            throw PlatformException(code: 'camera_access_denied');
          }
          return _file.path;
        });
        await _pump(tester, entry.value());
        await _tapAsync(tester, find.text('Gallery'));

        await _tapAsync(tester, find.text('Retake Photo'));

        expect(find.byType(Image), findsNothing);
        expect(find.text('Gallery'), findsOneWidget);
        expect(find.byType(CameraDeniedPanel), findsOneWidget);
      });

      testWidgets('inert while a camera pick is open too', (tester) async {
        final pending = Completer<String?>();
        _stub((_) => pending.future);
        await _pump(tester, entry.value());

        await _tapAsync(tester, find.text('Capture'));
        expect(_onPressed(tester, 'Gallery'), isNull);
        expect(_onPressed(tester, 'Capture'), isNull);

        pending.complete(null);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        expect(_onPressed(tester, 'Gallery'), isNotNull);
      });

      testWidgets('screen reader reads "Choose from gallery" once', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, entry.value());

        expect(find.bySemanticsLabel('Choose from gallery'), findsOneWidget);
        expect(find.bySemanticsLabel('Gallery'), findsNothing);
        handle.dispose();
      });

      testWidgets('48 dp targets side by side at 1.0, stacked at 2.0', (
        tester,
      ) async {
        await _pump(tester, entry.value());
        var capture = tester.getRect(_button('Capture'));
        var gallery = tester.getRect(_button('Gallery'));
        expect(capture.height, greaterThanOrEqualTo(48));
        expect(gallery.height, greaterThanOrEqualTo(48));
        expect(gallery.left, greaterThan(capture.right));
        expect(gallery.right, lessThanOrEqualTo(393));

        await _pump(
          tester,
          entry.value(),
          size: const Size(360, 800),
          textScale: 2.0,
        );
        await tester.ensureVisible(find.text('Gallery'));
        await tester.pump();
        capture = tester.getRect(_button('Capture'));
        gallery = tester.getRect(_button('Gallery'));
        expect(gallery.top, greaterThanOrEqualTo(capture.bottom));
        expect(gallery.height, greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull);
      });
    });
  }
}

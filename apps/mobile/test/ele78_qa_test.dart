// QA gap tests for ELE-78 (camera-denied state on Phase 2).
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

Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: page));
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

/// Lets real async work (file IO, channel replies) finish.
Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
}

void _stub(Future<Object?> Function(MethodCall call) handler) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_pickerChannel, handler);
}

SemenTestPage _semen() =>
    SemenTestPage(flowState: TestFlowState(phLevel: 7.4), client: AiClient());

void main() {
  setUpAll(() {
    _file = File('${Directory.systemTemp.path}/ele78_qa_test.png')
      ..writeAsBytesSync(_png);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pickerChannel, null);
  });

  testWidgets('the shared panel keeps its icon, size and white text', (
    tester,
  ) async {
    await _pump(
      tester,
      Scaffold(
        body: CameraDeniedPanel(message: 'msg'),
      ),
    );

    final icon = tester.widget<Icon>(find.byType(Icon).first);
    expect(icon.icon, Icons.no_photography_outlined);
    expect(icon.size, 40);
    expect(icon.color, Colors.white70);
    expect(tester.widget<Text>(find.text('msg')).style?.color, Colors.white);
    // ELE-96: the gallery button moved to the action row.
    expect(find.byIcon(Icons.photo_library_outlined), findsNothing);
  });

  testWidgets('Phase 1 and Phase 2 deny with the same panel and the button '
      'asks the gallery', (tester) async {
    for (final page in <Widget>[
      PhTestPage(client: AiClient()),
      _semen(),
    ]) {
      final sources = <int>[];
      _stub((call) async {
        if (call.method != 'pickImage') return null;
        sources.add(call.arguments['source'] as int);
        if (call.arguments['source'] == 0) {
          throw PlatformException(code: 'camera_access_denied');
        }
        return null;
      });
      await _pump(tester, page);
      await _tapAsync(tester, find.text('Capture'));
      expect(find.byType(CameraDeniedPanel), findsOneWidget);

      await _tapAsync(tester, find.text('Gallery'));
      expect(sources, [0, 1]);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the panel disappears at once while a gallery pick is pending', (
    tester,
  ) async {
    final pending = Completer<String?>();
    var picks = 0;
    _stub((call) async {
      if (call.method != 'pickImage') return null;
      picks++;
      if (call.arguments['source'] == 0) {
        throw PlatformException(code: 'camera_access_denied');
      }
      return pending.future;
    });
    await _pump(tester, _semen());
    await _tapAsync(tester, find.text('Capture'));
    await _tapAsync(tester, find.text('Gallery'));

    // ELE-96: the Gallery button stays in the row but is inert while the
    // first pick is open, so there is no double tap.
    expect(find.byType(CameraDeniedPanel), findsNothing);
    final gallery = find.ancestor(
      of: find.text('Gallery'),
      matching: find.byType(FilledButton),
    );
    expect(tester.widget<FilledButton>(gallery).onPressed, isNull);
    expect(picks, 2);

    pending.complete(_file.path);
    await _settle(tester);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('the denied state survives a rebuild', (tester) async {
    _stub((call) async => throw PlatformException(code: 'camera_access_denied'));
    await _pump(tester, _semen());
    await _tapAsync(tester, find.text('Capture'));

    tester.view.physicalSize = const Size(500, 900);
    await tester.pump();
    await tester.pump();

    expect(find.byType(CameraDeniedPanel), findsOneWidget);
  });

  group('leaving the page while a pick is pending does not throw', () {
    testWidgets('picker denies after dispose', (tester) async {
      final pending = Completer<String?>();
      _stub((call) => pending.future);
      await _pump(tester, _semen());
      await _tapAsync(tester, find.text('Capture'));

      await tester.pumpWidget(const SizedBox());
      pending.completeError(PlatformException(code: 'camera_access_denied'));
      await _settle(tester);

      expect(tester.takeException(), isNull);
    });

    testWidgets('picker succeeds after dispose', (tester) async {
      final pending = Completer<String?>();
      _stub((call) => pending.future);
      await _pump(tester, _semen());
      await _tapAsync(tester, find.text('Capture'));

      await tester.pumpWidget(const SizedBox());
      pending.complete(_file.path);
      await _settle(tester);

      expect(tester.takeException(), isNull);
    });

    testWidgets('unreadable file after dispose', (tester) async {
      final pending = Completer<String?>();
      _stub((call) => pending.future);
      await _pump(tester, _semen());
      await _tapAsync(tester, find.text('Capture'));

      await tester.pumpWidget(const SizedBox());
      pending.complete('${Directory.systemTemp.path}/ele78_missing.png');
      await _settle(tester);

      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('an unreadable picked file shows the generic error', (
    tester,
  ) async {
    _stub((call) async => '${Directory.systemTemp.path}/ele78_missing.png');
    await _pump(tester, _semen());

    await _tapAsync(tester, find.text('Capture'));

    expect(find.textContaining('Could not open the camera'), findsOneWidget);
    expect(find.byType(CameraDeniedPanel), findsNothing);
  });
}

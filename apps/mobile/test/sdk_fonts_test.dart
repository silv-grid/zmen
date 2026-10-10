import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/sdk_fonts.dart';

Future<Uint8List> _render(WidgetTester tester, IconData icon) async {
  final key = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RepaintBoundary(
          key: key,
          child: ColoredBox(
            color: Colors.white,
            child: Icon(icon, size: 48, color: Colors.black),
          ),
        ),
      ),
    ),
  );
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return data!.buffer.asUint8List();
  }))!;
}

void main() {
  setUpAll(loadSdkFonts);

  testWidgets('Material icons render real glyphs, not the fallback box', (
    tester,
  ) async {
    final home = await _render(tester, Icons.home);
    final settings = await _render(tester, Icons.settings);

    bool hasInk(Uint8List px) {
      for (var i = 0; i < px.length; i += 4) {
        if (px[i] != 255) return true;
      }
      return false;
    }

    expect(hasInk(home), isTrue, reason: 'home drew nothing');
    // A missing font draws the same fallback box for every codepoint, so two
    // different icons must not be pixel-identical.
    expect(home, isNot(equals(settings)), reason: 'icons render as one box');
  });

  group('resolveFontFile', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('sdk_fonts_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('finds a file whatever its case', () {
      File('${dir.path}/MaterialIcons-Regular.otf').writeAsBytesSync([0]);
      final f = resolveFontFile(dir, 'materialicons-regular.otf');
      expect(f.path, endsWith('MaterialIcons-Regular.otf'));
    });

    test('throws when the file is absent', () {
      expect(
        () => resolveFontFile(dir, 'materialicons-regular.otf'),
        throwsStateError,
      );
    });

    test('loadSdkFonts throws when the directory lacks the fonts', () {
      expect(() => loadSdkFonts(fontsDir: dir), throwsStateError);
    });
  });
}

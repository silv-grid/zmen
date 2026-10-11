import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/bundled_fonts.dart';

/// Guards the golden harness: every weight the app uses must render with its
/// own bundled font file, not fall back to a neighbouring weight (ELE-73).

const _families = ['PlusJakartaSans', 'Inter'];
const _weights = {
  'w400': FontWeight.w400,
  'w500': FontWeight.w500,
  'w600': FontWeight.w600,
  'w700': FontWeight.w700,
};
const _sample = 'Screening support only 0123';

/// usWeightClass from the OS/2 table of a TTF.
int _os2Weight(Uint8List d) {
  final b = ByteData.view(d.buffer, d.offsetInBytes, d.length);
  final tables = b.getUint16(4);
  for (var i = 0; i < tables; i++) {
    final rec = 12 + 16 * i;
    final tag = String.fromCharCodes(d.sublist(rec, rec + 4));
    if (tag == 'OS/2') return b.getUint16(b.getUint32(rec + 8) + 4);
  }
  throw StateError('no OS/2 table');
}

Future<List<int>> _pixels(String family, FontWeight weight) async {
  final painter = TextPainter(
    text: TextSpan(
      text: _sample,
      style: TextStyle(
        fontFamily: family,
        fontWeight: weight,
        fontSize: 32,
        color: Colors.black,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, painter.width + 8, painter.height + 8),
    Paint()..color = Colors.white,
  );
  painter.paint(canvas, const Offset(4, 4));
  final image = await recorder
      .endRecording()
      .toImage((painter.width + 8).ceil(), (painter.height + 8).ceil());
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  return data!.buffer.asUint8List().toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadBundledFonts);

  test('each bundled file declares the weight its name and pubspec claim', () {
    const expected = {
      'PlusJakartaSans-Regular.ttf': 400,
      'PlusJakartaSans-Medium.ttf': 500,
      'PlusJakartaSans-SemiBold.ttf': 600,
      'PlusJakartaSans-Bold.ttf': 700,
      'PlusJakartaSans-ExtraBold.ttf': 800,
      'Inter-Regular.ttf': 400,
      'Inter-Medium.ttf': 500,
      'Inter-SemiBold.ttf': 600,
      'Inter-Bold.ttf': 700,
    };
    expected.forEach((file, weight) {
      final f = File('assets/fonts/$file');
      expect(f.existsSync(), isTrue, reason: '$file is missing');
      expect(_os2Weight(f.readAsBytesSync()), weight, reason: file);
    });
  });

  for (final family in _families) {
    testWidgets('$family renders w400, w500, w600, w700 with distinct glyphs',
        (tester) async {
      final widths = <String, double>{};
      final pixels = <String, List<int>>{};
      await tester.runAsync(() async {
        for (final e in _weights.entries) {
          final p = TextPainter(
            text: TextSpan(
              text: _sample,
              style: TextStyle(
                fontFamily: family,
                fontWeight: e.value,
                fontSize: 32,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          widths[e.key] = p.width;
          pixels[e.key] = await _pixels(family, e.value);
        }
      });

      final keys = _weights.keys.toList();
      for (var i = 0; i < keys.length; i++) {
        for (var j = i + 1; j < keys.length; j++) {
          final a = keys[i], b = keys[j];
          final same = widths[a] == widths[b] &&
              pixels[a]!.length == pixels[b]!.length &&
              _equal(pixels[a]!, pixels[b]!);
          expect(same, isFalse,
              reason: '$family $a renders identically to $b '
                  '(weight fell back to another file). widths: $widths');
        }
      }
      // Heavier weights are wider in both families.
      expect(widths['w400']! < widths['w500']!, isTrue, reason: '$widths');
      expect(widths['w500']! < widths['w600']!, isTrue, reason: '$widths');
      expect(widths['w600']! < widths['w700']!, isTrue, reason: '$widths');
    });
  }
}

bool _equal(List<int> a, List<int> b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

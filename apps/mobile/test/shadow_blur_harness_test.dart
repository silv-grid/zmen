import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show RenderRepaintBoundary, debugDisableShadows;
import 'package:flutter_test/flutter_test.dart';

/// Proves the golden harness setting from `screens_golden_test.dart`: with
/// `debugDisableShadows = false` a BoxShadow is blurred, so pixels at the
/// shadow edge are partly blended. With the flutter_test default (true) the
/// shadow is a hard band and every pixel is either background or full shadow.
final _key = GlobalKey();

Widget _box() => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: RepaintBoundary(
      key: _key,
      child: Container(
        width: 200,
        height: 200,
        color: Colors.white,
        alignment: Alignment.center,
        child: Container(
          width: 60,
          height: 60,
          decoration: const BoxDecoration(
            color: Colors.white,
            boxShadow: [BoxShadow(color: Colors.black, blurRadius: 40)],
          ),
        ),
      ),
    ),
  ),
);

/// Red channel of the pixel `dx` to the right of the box's right edge (x=130).
Future<int> _edgeRed(WidgetTester tester, {required bool blur}) async {
  final previous = debugDisableShadows;
  debugDisableShadows = !blur;
  try {
    await tester.pumpWidget(_box());
    final red = await tester.runAsync(() async {
      final boundary =
          _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      const x = 140, y = 100;
      return data!.getUint8((y * image.width + x) * 4);
    });
    return red!;
  } finally {
    debugDisableShadows = previous;
  }
}

void main() {
  testWidgets('blur on: a pixel near the shadow edge is partly blended', (
    tester,
  ) async {
    final red = await _edgeRed(tester, blur: true);
    expect(red, greaterThan(10), reason: 'not full shadow black');
    expect(red, lessThan(245), reason: 'not plain white background');
  });

  testWidgets('blur off: the same pixel is a hard band, not blended', (
    tester,
  ) async {
    final red = await _edgeRed(tester, blur: false);
    expect(red == 0 || red == 255, isTrue, reason: 'got blended red $red');
  });
}

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The scale anything (a [FittedBox], a Transform) really paints [text] at:
/// the paint transform from the text to the screen. 1.0 means the natural
/// size; below 1 the text was shrunk to fit. Works whether or not a
/// [FittedBox] is present, so a layout that dropped it reads as 1.0. Needs a
/// view with a device pixel ratio of 1.
double fitRatio(WidgetTester tester, Finder text) {
  return tester.renderObject(text).getTransformTo(null).entry(0, 0);
}

/// The font size in logical px the user actually sees for [text]: the style's
/// [baseSize] times the system text [scale] times the [fitRatio] (capped at 1
/// so a roomy box never counts as magnification).
double effectiveSize(
  WidgetTester tester,
  Finder text, {
  required double baseSize,
  required double scale,
}) {
  final ratio = fitRatio(tester, text);
  return baseSize * scale * (ratio < 1 ? ratio : 1);
}

/// True when no word of [p] is split across lines and nothing is cut off. A
/// word split over two lines yields two selection boxes.
bool wordsAreWhole(RenderParagraph p) {
  if (p.didExceedMaxLines) return false;
  var start = 0;
  for (final word in p.text.toPlainText().split(' ')) {
    final boxes = p.getBoxesForSelection(
      TextSelection(baseOffset: start, extentOffset: start + word.length),
    );
    if (boxes.length != 1) return false;
    start += word.length + 1;
  }
  return true;
}

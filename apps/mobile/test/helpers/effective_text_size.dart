import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The font size in logical px the user really sees for [text]: the style's
/// [baseSize] times the system text [scale] times the scale of the paint
/// transform from the text to the screen (a `FittedBox` shrinking it). Needs
/// a view with a device pixel ratio of 1.
double effectiveTextSize(
  WidgetTester tester,
  Finder text, {
  required double baseSize,
  required double scale,
}) {
  final paint = tester.renderObject(text).getTransformTo(null).entry(0, 0);
  return baseSize * scale * paint;
}

/// True when no word of [text] is split across lines and nothing is cut off.
/// A word split over two lines yields two selection boxes.
bool wordsAreWhole(WidgetTester tester, Finder text) {
  final p = tester.renderObject<RenderParagraph>(text);
  if (p.didExceedMaxLines) return false;
  final full = p.text.toPlainText();
  var start = 0;
  for (final word in full.split(' ')) {
    final boxes = p.getBoxesForSelection(
      TextSelection(baseOffset: start, extentOffset: start + word.length),
    );
    if (boxes.length != 1) return false;
    start += word.length + 1;
  }
  return true;
}

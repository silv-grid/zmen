import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The scale a [FittedBox] around [text] really paints it at: the paint
/// transform from the text to the screen. 1.0 means the natural size; below 1
/// the text was shrunk to fit. Needs a view with a device pixel ratio of 1.
double fitRatio(WidgetTester tester, Finder text) {
  expect(
    find.ancestor(of: text, matching: find.byType(FittedBox)),
    findsWidgets,
    reason: 'text is not inside a FittedBox',
  );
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

import 'package:flutter/rendering.dart';

/// How many lines [p] laid its text out on: one selection box per line.
int lineCount(RenderParagraph p) {
  final length = p.text.toPlainText().length;
  return p
      .getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: length))
      .length;
}
